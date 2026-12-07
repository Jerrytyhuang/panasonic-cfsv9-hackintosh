// SPDX-License-Identifier: BSD-3-Clause
// Copyright (c) 2026, Jerrytyhuang
//
// PanaFanControl: fan / power-limit control for the Panasonic Let's note CF-SV9 through the firmware's
// own ACPI methods (Intel DPTF interface in SSDT "DptfTabl"). It never writes the EC directly.
//
//   EC0.TFN1._FSL(n)  manual fan level 0-100 % (0 = back to EC automatic)  -> EC88(0xB5, 0x77, n, 0)
//   EC0.SEFM(n)       fan curve: 0 = standard, 1 = alternate (EC code 0x05)  -> EC88(0xB5, 0x79, ..)
//   EC0.SEPL(n)       CPU power limit: 1 = on (firmware values), 0 = off      -> EC88(0xB5, 0xCA/0xCB, ..)
//
// Nothing is changed at boot. Userspace (console user only) sets the IORegistry properties
// "FanLevel", "FanCurve", "PowerLimit" (IORegistryEntrySetCFProperties); CircleScroll's Fan menu and
// the fanctl tool do this. Before sleep, power-off and restart the fan level goes back to automatic.
// The EC keeps its own over-temperature protection in every mode.
#include <IOKit/IOService.h>
#include <IOKit/IOLib.h>
#include <IOKit/IOUserClient.h>
#include <IOKit/IOMessage.h>
#include <IOKit/pwr_mgt/RootDomain.h>
#include <IOKit/acpi/IOACPIPlatformDevice.h>
#include <libkern/c++/OSDictionary.h>
#include <libkern/c++/OSNumber.h>
#include <libkern/c++/OSBoolean.h>
#include <kern/task.h>

class PanaFanControl : public IOService {
	OSDeclareDefaultStructors(PanaFanControl)

	IOACPIPlatformDevice *ec {nullptr};
	IOACPIPlatformDevice *fan {nullptr};
	IOLock *lock {nullptr};
	IONotifier *sleepNotifier {nullptr};
	bool levelChanged {false};

	IOReturn call1(IOACPIPlatformDevice *dev, const char *method, UInt32 arg);
	UInt32 readInt(IOACPIPlatformDevice *dev, const char *name);
	void publishState();
	static IOReturn powerHandler(void *target, void *refCon, UInt32 messageType, IOService *provider,
	                             void *messageArgument, vm_size_t argSize);

public:
	bool start(IOService *provider) override;
	void stop(IOService *provider) override;
	IOReturn setProperties(OSObject *properties) override;
};

OSDefineMetaClassAndStructors(PanaFanControl, IOService)

static const UInt32 kMinManualLevel = 20;   // manual levels below this are raised to it (0 = automatic)

IOReturn PanaFanControl::call1(IOACPIPlatformDevice *dev, const char *method, UInt32 arg) {
	auto n = OSNumber::withNumber(arg, 32);
	if (!n) return kIOReturnNoMemory;
	OSObject *params[1] = { n };
	OSObject *result = nullptr;
	IOReturn r = dev->evaluateObject(method, &result, params, 1);
	OSSafeReleaseNULL(result);
	n->release();
	IOLog("PanaFanControl: %s(%u) -> 0x%x\n", method, arg, r);
	return r;
}

UInt32 PanaFanControl::readInt(IOACPIPlatformDevice *dev, const char *name) {
	UInt32 v = 0xFFFFFFFF;
	dev->evaluateInteger(name, &v);
	return v;
}

void PanaFanControl::publishState() {
	// Read back what the firmware stored (PEN1 = manual level, CEFM = curve, EPLE = power limit).
	setProperty("FanLevel", readInt(ec, "PEN1"), 32);
	setProperty("FanCurve", readInt(ec, "CEFM"), 32);
	setProperty("PowerLimit", readInt(ec, "EPLE"), 32);
}

static IOACPIPlatformDevice *findChild(IOACPIPlatformDevice *parent, const char *name) {
	IOACPIPlatformDevice *found = nullptr;
	if (auto it = parent->getChildIterator(gIOACPIPlane)) {
		while (auto o = it->getNextObject()) {
			auto d = OSDynamicCast(IOACPIPlatformDevice, o);
			if (d && d->getName() && strncmp(d->getName(), name, 4) == 0) { found = d; break; }
		}
		it->release();
	}
	return found;
}

bool PanaFanControl::start(IOService *provider) {
	ec = OSDynamicCast(IOACPIPlatformDevice, provider);
	if (!ec || !IOService::start(provider)) return false;

	// Only attach where the firmware really has this interface (CF-SV9 DptfTabl).
	const char *need[] = { "SEFM", "CEFM", "SEPL", "EPLE", "PEN1", "TFN1" };
	for (auto n : need) {
		if (ec->validateObject(n) != kIOReturnSuccess) {
			IOLog("PanaFanControl: %s missing, not attaching\n", n);
			return false;
		}
	}
	fan = findChild(ec, "TFN1");
	if (!fan || fan->validateObject("_FSL") != kIOReturnSuccess) {
		IOLog("PanaFanControl: TFN1._FSL not found, not attaching\n");
		return false;
	}
	fan->retain();
	ec->retain();

	lock = IOLockAlloc();
	if (!lock) return false;
	sleepNotifier = registerPrioritySleepWakeInterest(powerHandler, this);
	setProperty("MinManualLevel", kMinManualLevel, 32);
	publishState();
	registerService();
	IOLog("PanaFanControl: ready (nothing changed)\n");
	return true;
}

void PanaFanControl::stop(IOService *provider) {
	if (sleepNotifier) { sleepNotifier->remove(); sleepNotifier = nullptr; }
	if (levelChanged) call1(fan, "_FSL", 0);
	if (lock) { IOLockFree(lock); lock = nullptr; }
	OSSafeReleaseNULL(fan);
	OSSafeReleaseNULL(ec);
	IOService::stop(provider);
}

IOReturn PanaFanControl::powerHandler(void *target, void *, UInt32 messageType, IOService *, void *, vm_size_t) {
	auto self = static_cast<PanaFanControl *>(target);
	if (messageType == kIOMessageSystemWillSleep || messageType == kIOMessageSystemWillPowerOff ||
	    messageType == kIOMessageSystemWillRestart) {
		IOLockLock(self->lock);
		if (self->levelChanged) {
			self->call1(self->fan, "_FSL", 0);   // back to EC automatic
			self->levelChanged = false;
			self->publishState();
		}
		IOLockUnlock(self->lock);
	}
	return kIOReturnSuccess;
}

IOReturn PanaFanControl::setProperties(OSObject *properties) {
	// Only the user logged in at the console (or root) may change the fan.
	if (IOUserClient::clientHasPrivilege(current_task(), kIOClientPrivilegeLocalUser) != kIOReturnSuccess &&
	    IOUserClient::clientHasPrivilege(current_task(), kIOClientPrivilegeAdministrator) != kIOReturnSuccess)
		return kIOReturnNotPrivileged;
	auto dict = OSDynamicCast(OSDictionary, properties);
	if (!dict) return kIOReturnBadArgument;

	auto level = OSDynamicCast(OSNumber, dict->getObject("FanLevel"));
	auto curve = OSDynamicCast(OSNumber, dict->getObject("FanCurve"));
	auto plim  = OSDynamicCast(OSNumber, dict->getObject("PowerLimit"));
	if (!level && !curve && !plim) return kIOReturnUnsupported;
	if (level && level->unsigned32BitValue() > 100) return kIOReturnBadArgument;
	if (curve && curve->unsigned32BitValue() > 1) return kIOReturnBadArgument;
	if (plim && plim->unsigned32BitValue() > 1) return kIOReturnBadArgument;

	IOReturn r = kIOReturnSuccess;
	IOLockLock(lock);
	if (curve) r |= call1(ec, "SEFM", curve->unsigned32BitValue());
	if (plim) r |= call1(ec, "SEPL", plim->unsigned32BitValue());
	if (level) {
		UInt32 v = level->unsigned32BitValue();
		if (v != 0 && v < kMinManualLevel) v = kMinManualLevel;
		v &= ~1U;   // firmware step size is 2 %
		r |= call1(fan, "_FSL", v);
		levelChanged = v != 0;
	}
	publishState();
	IOLockUnlock(lock);
	return r == kIOReturnSuccess ? kIOReturnSuccess : kIOReturnError;
}
