#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#import <Carbon/Carbon.h>

// Carbon delivers only the two hot keys. No event tap, clipboard access or network.
static EventHotKeyRef copyKey, pasteKey;
static BOOL paused;
static NSStatusItem *statusItem;
static NSString *lastStatus;

static BOOL IsVSCode(NSString *bid) {
    return [bid isEqual:@"com.microsoft.VSCode"] || [bid isEqual:@"com.microsoft.VSCodeInsiders"];
}
static BOOL IsTerminal(NSString *bid) {
    return [@[@"com.apple.Terminal", @"com.googlecode.iterm2", @"com.mitchellh.ghostty",
              @"net.kovidgoyal.kitty", @"org.alacritty", @"com.github.wez.wezterm"] containsObject:bid ?: @""];
}
static BOOL Selected(pid_t pid) {
    AXUIElementRef app=AXUIElementCreateApplication(pid);
    AXUIElementSetMessagingTimeout(app,0.20);
    CFTypeRef element=NULL,range=NULL;
    BOOL selected=NO;
    if (AXUIElementCopyAttributeValue(app,kAXFocusedUIElementAttribute,&element)==kAXErrorSuccess && element) {
        AXUIElementRef focused=(AXUIElementRef)element;
        AXUIElementSetMessagingTimeout(focused,0.20);
        if (AXUIElementCopyAttributeValue(focused,kAXSelectedTextRangeAttribute,&range)==kAXErrorSuccess && range &&
            CFGetTypeID(range)==AXValueGetTypeID()) {
            CFRange bounds={0,0};
            selected=AXValueGetValue((AXValueRef)range,kAXValueCFRangeType,&bounds) && bounds.length>0;
        }
    }
    if(range)CFRelease(range);
    if(element)CFRelease(element);
    CFRelease(app);
    return selected;
}
static void Dispatch(pid_t pid, CGKeyCode key, CGEventFlags flags) {
    if(NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier!=pid)return;
    CGEventSourceRef src=CGEventSourceCreate(kCGEventSourceStatePrivate);
    if(!src)return;
    for(int i=0;i<2;i++){
        CGEventRef ev=CGEventCreateKeyboardEvent(src,key,i==0);
        if(ev) {
            CGEventSetFlags(ev,flags);
            CGEventPostToPid(pid,ev);
            CFRelease(ev);
        }
    }
    CFRelease(src);
}
static OSStatus Pressed(EventHandlerCallRef handler, EventRef event, void *context) {
    @autoreleasepool {
        EventHotKeyID hot={0};
        if(GetEventParameter(event,kEventParamDirectObject,typeEventHotKeyID,NULL,sizeof(hot),NULL,&hot)!=noErr ||
           hot.signature!='DCK1' || (hot.id!=1 && hot.id!=2))return eventNotHandledErr;
        NSRunningApplication *front=NSWorkspace.sharedWorkspace.frontmostApplication;
        if(!front || front.processIdentifier<=0)return noErr;
        BOOL copy=hot.id==1;
        BOOL useControl=IsVSCode(front.bundleIdentifier) ||
                        (copy && IsTerminal(front.bundleIdentifier) && !Selected(front.processIdentifier));
        Dispatch(front.processIdentifier,copy?kVK_ANSI_C:kVK_ANSI_V,
                 useControl?kCGEventFlagMaskControl:kCGEventFlagMaskCommand);
        return noErr;
    }
}
static void Unregister(void) {
    if(copyKey)UnregisterEventHotKey(copyKey);
    if(pasteKey)UnregisterEventHotKey(pasteKey);
    copyKey=pasteKey=NULL;
}
static void Refresh(void) {
    BOOL trusted=AXIsProcessTrusted();
    BOOL vscode=IsVSCode(NSWorkspace.sharedWorkspace.frontmostApplication.bundleIdentifier);
    if(!trusted || paused || vscode)Unregister();
    else if(!copyKey || !pasteKey) {
        Unregister();
        EventHotKeyID c={'DCK1',1},v={'DCK1',2};
        OSStatus a=RegisterEventHotKey(kVK_ANSI_C,controlKey,c,GetApplicationEventTarget(),0,&copyKey);
        OSStatus b=RegisterEventHotKey(kVK_ANSI_V,controlKey,v,GetApplicationEventTarget(),0,&pasteKey);
        if(a!=noErr || b!=noErr)Unregister();
    }
    NSString *s=!trusted?@"请允许辅助功能权限":paused?@"已暂停":vscode?@"VS Code 使用编辑器快捷键":
                 (copyKey && pasteKey)?@"Ctrl+C / Ctrl+V 已启用":@"快捷键被其他应用占用";
    if(![s isEqual:lastStatus]){
        lastStatus=s;
        statusItem.button.toolTip=s;
        [statusItem.menu itemAtIndex:0].title=s;
        NSLog(@"DevCopyKeys: %@",s);
    }
}
@interface AppDelegate:NSObject<NSApplicationDelegate>
@end
@implementation AppDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    statusItem=[[NSStatusBar systemStatusBar] statusItemWithLength:NSVariableStatusItemLength];
    statusItem.button.image=[NSImage imageWithSystemSymbolName:@"keyboard" accessibilityDescription:@"DevCopyKeys"];
    NSMenu *m=[NSMenu new];
    [m addItemWithTitle:@"正在启动" action:nil keyEquivalent:@""];
    [m addItemWithTitle:@"暂停快捷键" action:@selector(toggle:) keyEquivalent:@""].target=self;
    [m addItemWithTitle:@"辅助功能设置…" action:@selector(settings:) keyEquivalent:@""].target=self;
    [m addItemWithTitle:@"退出 DevCopyKeys" action:@selector(terminate:) keyEquivalent:@""].target=NSApp;
    statusItem.menu=m;
    EventTypeSpec spec={kEventClassKeyboard,kEventHotKeyPressed};
    InstallApplicationEventHandler(Pressed,1,&spec,NULL,NULL);
    [NSWorkspace.sharedWorkspace.notificationCenter addObserverForName:NSWorkspaceDidActivateApplicationNotification
        object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){Refresh();}];
    Refresh();
    [NSTimer scheduledTimerWithTimeInterval:2.0 repeats:YES block:^(NSTimer *t){Refresh();}];
}
- (void)toggle:(NSMenuItem *)sender { paused=!paused;sender.title=paused?@"恢复快捷键":@"暂停快捷键";Refresh(); }
- (void)settings:(id)sender {
    [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"]];
}
- (void)applicationWillTerminate:(NSNotification *)notification {Unregister();}
@end
int main(int argc,char **argv) {
    @autoreleasepool {
        NSApplication *app=[NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        AppDelegate *delegate=[AppDelegate new];
        app.delegate=delegate;
        if(argc>1 && strcmp(argv[1],"--request-access")==0)
            AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)@{(__bridge NSString *)kAXTrustedCheckOptionPrompt:@YES});
        [app run];
        (void)delegate;
    }
}
