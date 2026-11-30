#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>

static NSString *const targetKey = @"LockedInputSourceID";

static NSString *sourceProperty(TISInputSourceRef source, CFStringRef key) {
    return source ? (__bridge NSString *)TISGetInputSourceProperty(source, key) : nil;
}

static NSString *currentID(void) {
    TISInputSourceRef source = TISCopyCurrentKeyboardInputSource();
    NSString *identifier = sourceProperty(source, kTISPropertyInputSourceID);
    if (source) CFRelease(source);
    return identifier;
}

static NSArray *keyboardSources(void) {
    NSDictionary *filter = @{
        (__bridge NSString *)kTISPropertyInputSourceCategory: (__bridge NSString *)kTISCategoryKeyboardInputSource,
        (__bridge NSString *)kTISPropertyInputSourceIsSelectCapable: @YES,
        (__bridge NSString *)kTISPropertyInputSourceIsEnabled: @YES
    };
    return CFBridgingRelease(TISCreateInputSourceList((__bridge CFDictionaryRef)filter, false)) ?: @[];
}

@interface InputLock : NSObject <NSApplicationDelegate, NSMenuDelegate>
@property (strong) NSStatusItem *item;
@property (copy) NSString *target;
@property (copy) NSString *targetName;
@property (copy) NSString *state;
@property (strong) NSTimer *timer;
@end

@implementation InputLock
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    self.target = [NSUserDefaults.standardUserDefaults stringForKey:targetKey];
    self.item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    NSMenu *menu = [NSMenu new];
    menu.delegate = self;
    self.item.menu = menu;
    NSDistributedNotificationCenter *center = NSDistributedNotificationCenter.defaultCenter;
    for (NSString *name in @[(__bridge NSString *)kTISNotifySelectedKeyboardInputSourceChanged,
                             (__bridge NSString *)kTISNotifyEnabledKeyboardInputSourcesChanged]) {
        [center addObserver:self selector:@selector(changed:) name:name object:nil];
    }
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(changed:)
        name:NSWorkspaceDidActivateApplicationNotification object:nil];
    [self configureTimer];
    [self reconcile];
}

- (void)configureTimer {
    [self.timer invalidate];
    self.timer = nil;
    if (self.target) {
        self.timer = [NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer *timer) {
            [self reconcile];
        }];
        self.timer.tolerance = 0.4;
    }
}

- (void)changed:(NSNotification *)notification {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(reconcile) object:nil];
    [self performSelector:@selector(reconcile) withObject:nil afterDelay:0.05];
}

- (void)showState:(NSString *)state symbol:(NSString *)symbol {
    self.state = state;
    self.item.button.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:state];
    self.item.button.toolTip = state;
}

- (void)reconcile {
    if (!self.target) {
        [self showState:@"输入法未锁定" symbol:@"lock.open"];
        return;
    }
    NSString *current = currentID();
    if (![current isEqual:self.target] || !self.targetName) {
        BOOL found = NO;
        for (id entry in keyboardSources()) {
            TISInputSourceRef source = (__bridge TISInputSourceRef)entry;
            if (![sourceProperty(source, kTISPropertyInputSourceID) isEqual:self.target]) continue;
            found = YES;
            self.targetName = sourceProperty(source, kTISPropertyLocalizedName) ?: self.target;
            if (![current isEqual:self.target]) {
                if (!current || IsSecureEventInputEnabled() || TISSelectInputSource(source) != noErr ||
                    ![currentID() isEqual:self.target]) {
                    [self showState:[@"等待恢复 · " stringByAppendingString:self.targetName] symbol:@"clock"];
                    return;
                }
            }
            break;
        }
        if (!found) {
            [self showState:@"目标输入法不可用，请重新选择或启用" symbol:@"exclamationmark.triangle"];
            return;
        }
    }
    [self showState:[@"已锁定 · " stringByAppendingString:self.targetName] symbol:@"lock.fill"];
}

- (void)choose:(NSMenuItem *)sender {
    self.target = sender.representedObject;
    self.targetName = nil;
    if (self.target) {
        [NSUserDefaults.standardUserDefaults setObject:self.target forKey:targetKey];
    } else {
        [NSUserDefaults.standardUserDefaults removeObjectForKey:targetKey];
    }
    [self configureTimer];
    [self reconcile];
}

- (NSMenuItem *)addChoice:(NSString *)title identifier:(NSString *)identifier menu:(NSMenu *)menu {
    NSMenuItem *item = [menu addItemWithTitle:title action:@selector(choose:) keyEquivalent:@""];
    item.target = self;
    item.representedObject = identifier;
    return item;
}

- (void)menuNeedsUpdate:(NSMenu *)menu {
    [menu removeAllItems];
    [menu addItemWithTitle:self.state ?: @"输入法锁" action:nil keyEquivalent:@""];
    NSString *current = currentID();
    NSArray *sources = keyboardSources();
    for (id entry in sources) {
        TISInputSourceRef source = (__bridge TISInputSourceRef)entry;
        if ([sourceProperty(source, kTISPropertyInputSourceID) isEqual:current]) {
            NSString *name = sourceProperty(source, kTISPropertyLocalizedName) ?: current;
            if (![current isEqual:self.target]) {
                [self addChoice:[@"锁定当前输入法 · " stringByAppendingString:name] identifier:current menu:menu];
            }
            break;
        }
    }
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"选择要锁定的输入法" action:nil keyEquivalent:@""];
    for (id entry in sources) {
        TISInputSourceRef source = (__bridge TISInputSourceRef)entry;
        NSString *identifier = sourceProperty(source, kTISPropertyInputSourceID);
        if (!identifier) continue;
        NSMenuItem *item = [self addChoice:sourceProperty(source, kTISPropertyLocalizedName) ?: identifier
                                identifier:identifier menu:menu];
        item.state = [identifier isEqual:self.target] ? NSControlStateValueOn : NSControlStateValueOff;
    }
    [menu addItem:NSMenuItem.separatorItem];
    if (self.target) [self addChoice:@"解除锁定" identifier:nil menu:menu];
    [menu addItemWithTitle:@"退出输入法锁" action:@selector(terminate:) keyEquivalent:@"q"].target = NSApp;
}
@end

int main(void) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        __attribute__((objc_precise_lifetime)) InputLock *delegate = [InputLock new];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
