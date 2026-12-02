#import <Foundation/Foundation.h>
#import <ApplicationServices/ApplicationServices.h>
extern int CGSGetDisplayModeDescriptionOfLength(CGDirectDisplayID, int, void *, int);
int main(int c, char **v){ for(int a=1;a<c;a++){ uint32_t b[0xD4/4]; CGSGetDisplayModeDescriptionOfLength(CGMainDisplayID(), atoi(v[a]), b, 0xD4);
 printf("#%s:", v[a]); for(int i=0;i<0xD4/4;i++) printf("%s%08x", i%8?" ":"\n  ", b[i]); printf("\n");}}
