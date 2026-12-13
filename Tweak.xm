#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString * const kPrefs = @"com.example.uiscale";
static BOOL gPanelShown = NO;
static UIWindow *gPanelWindow = nil;

static BOOL PrefBool(NSString *key, BOOL fallback) {
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    return value ? [value boolValue] : fallback;
}
static CGFloat PrefScale(void) {
    CGFloat v = [[NSUserDefaults standardUserDefaults] doubleForKey:@"scale"];
    return (v < 0.5 || v > 2.0) ? 1.0 : v;
}
static void SaveBool(NSString *key, BOOL value) {
    [[NSUserDefaults standardUserDefaults] setBool:value forKey:key];
}
static void SaveScale(CGFloat value) {
    [[NSUserDefaults standardUserDefaults] setDouble:value forKey:@"scale"];
}

@interface UIScalePanel : UIView
@property(nonatomic,strong) UILabel *valueLabel;
@end

static void ApplyScaleToView(UIView *view) {
    if (!view || !PrefBool(@"uiEnabled", YES)) return;
    CGFloat s = PrefScale();
    view.transform = CGAffineTransformMakeScale(s, s);
}

@implementation UIScalePanel
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.94];
        self.layer.cornerRadius = 16;
        self.layer.borderWidth = 1;
        self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.2].CGColor;

        UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(14, 10, 250, 28)];
        title.text = @"UIScale · Dual Mode";
        title.textColor = UIColor.whiteColor;
        title.font = [UIFont boldSystemFontOfSize:17];
        [self addSubview:title];

        UISlider *slider = [[UISlider alloc] initWithFrame:CGRectMake(14, 48, 250, 30)];
        slider.minimumValue = 0.5;
        slider.maximumValue = 2.0;
        slider.value = PrefScale();
        [slider addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
        [self addSubview:slider];

        self.valueLabel = [[UILabel alloc] initWithFrame:CGRectMake(14, 78, 250, 22)];
        self.valueLabel.textColor = UIColor.whiteColor;
        self.valueLabel.font = [UIFont systemFontOfSize:13];
        self.valueLabel.text = [NSString stringWithFormat:@"UI Scale: %.2fx", slider.value];
        [self addSubview:self.valueLabel];

        UIButton *ui = [self button:@"UI Scale: ON" y:108 action:@selector(toggleUI:)];
        ui.tag = 1; [self addSubview:ui];
        UIButton *metrics = [self button:@"UIKit Override: OFF" y:144 action:@selector(toggleMetrics:)];
        metrics.tag = 2; [self addSubview:metrics];
        UIButton *reset = [self button:@"Reset 1.00x" y:180 action:@selector(reset:)];
        [self addSubview:reset];
        UIButton *close = [self button:@"Close" y:216 action:@selector(close:)];
        [self addSubview:close];

        [self refreshButtons];
    }
    return self;
}
- (UIButton *)button:(NSString *)title y:(CGFloat)y action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = CGRectMake(14, y, 250, 30);
    b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
    b.layer.cornerRadius = 8;
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}
- (void)refreshButtons {
    UIButton *ui = (UIButton *)[self viewWithTag:1];
    UIButton *metrics = (UIButton *)[self viewWithTag:2];
    [ui setTitle:PrefBool(@"uiEnabled", YES) ? @"UI Scale: ON" : @"UI Scale: OFF" forState:UIControlStateNormal];
    [metrics setTitle:PrefBool(@"metricsEnabled", NO) ? @"UIKit Override: ON (experimental)" : @"UIKit Override: OFF" forState:UIControlStateNormal];
}
- (void)sliderChanged:(UISlider *)sender {
    SaveScale(sender.value);
    self.valueLabel.text = [NSString stringWithFormat:@"UI Scale: %.2fx", sender.value];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"UIScaleApply" object:nil];
}
- (void)toggleUI:(id)sender {
    SaveBool(@"uiEnabled", !PrefBool(@"uiEnabled", YES));
    self.valueLabel.text = [NSString stringWithFormat:@"UI Scale: %.2fx", PrefScale()];
    [self refreshButtons];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"UIScaleApply" object:nil];
}
- (void)toggleMetrics:(id)sender {
    SaveBool(@"metricsEnabled", !PrefBool(@"metricsEnabled", NO));
    [self refreshButtons];
}
- (void)reset:(id)sender {
    SaveScale(1.0); SaveBool(@"uiEnabled", YES); SaveBool(@"metricsEnabled", NO);
    self.valueLabel.text = @"UI Scale: 1.00x";
    for (UIView *v in UIApplication.sharedApplication.windows) v.transform = CGAffineTransformIdentity;
    [self refreshButtons];
}
- (void)close:(id)sender {
    gPanelWindow.hidden = YES;
    gPanelWindow = nil;
}
@end

static void ShowPanel(void) {
    if (gPanelWindow) { gPanelWindow.hidden = NO; return; }
    CGRect bounds = UIScreen.mainScreen.bounds;
    gPanelWindow = [[UIWindow alloc] initWithFrame:bounds];
    gPanelWindow.windowLevel = UIWindowLevelAlert + 10;
    UIViewController *vc = [UIViewController new];
    vc.view.backgroundColor = UIColor.clearColor;
    UIScalePanel *panel = [[UIScalePanel alloc] initWithFrame:CGRectMake((bounds.size.width-278)/2,
        (bounds.size.height-258)/2, 278, 258)];
    [vc.view addSubview:panel];
    gPanelWindow.rootViewController = vc;
    gPanelWindow.hidden = NO;
}

%hook UIViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (self.view.window && ![self isKindOfClass:NSClassFromString(@"UIAlertController")]) {
        if (PrefBool(@"uiEnabled", YES)) ApplyScaleToView(self.view);
        if (PrefBool(@"autoShow", YES) && !gPanelShown) {
            gPanelShown = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{ ShowPanel(); });
        }
    }
}
%end

// Experimental: alters reported screen metrics for apps that query UIScreen.
// This is not a system-wide DPI change and can break layout, touch mapping,
// rendering, or app assumptions. Keep disabled unless testing in a disposable app.
%hook UIScreen
- (CGFloat)scale {
    CGFloat original = %orig;
    if (!PrefBool(@"metricsEnabled", NO)) return original;
    return original * PrefScale();
}
- (CGFloat)nativeScale {
    CGFloat original = %orig;
    if (!PrefBool(@"metricsEnabled", NO)) return original;
    return original * PrefScale();
}
%end

%ctor {
    @autoreleasepool {
        [[NSNotificationCenter defaultCenter] addObserverForName:@"UIScaleApply"
            object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
                for (UIWindow *w in UIApplication.sharedApplication.windows) {
                    UIViewController *vc = w.rootViewController;
                    if (vc.view) {
                        vc.view.transform = CGAffineTransformIdentity;
                        ApplyScaleToView(vc.view);
                    }
                }
            }];
    }
}
