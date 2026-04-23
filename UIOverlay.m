#import "UIOverlay.h"

// ============================================================
// 颜色与样式常量
// ============================================================
#define kPrimaryColor    [UIColor colorWithRed:0.2 green:0.6 blue:1.0 alpha:1.0]
#define kDarkBgColor     [UIColor colorWithRed:0.1 green:0.1 blue:0.15 alpha:0.95]
#define kCardBgColor     [UIColor colorWithRed:0.15 green:0.15 blue:0.2 alpha:1.0]
#define kSuccessColor    [UIColor colorWithRed:0.2 green:0.8 blue:0.4 alpha:1.0]
#define kWarningColor    [UIColor colorWithRed:1.0 green:0.6 blue:0.2 alpha:1.0]
#define kTextWhite       [UIColor whiteColor]
#define kTextGray        [UIColor colorWithWhite:0.6 alpha:1.0]

static CGFloat const kFloatingBtnSize = 50.0;
static CGFloat const kPanelWidth = 320.0;
static CGFloat const kPanelHeight = 480.0;

// ============================================================
// UIOverlay 实现
// ============================================================

@interface UIOverlay () <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIWindow *overlayWindow;
@property (nonatomic, strong) UIButton *floatingButton;
@property (nonatomic, strong) UIView *panelView;
@property (nonatomic, strong) UIView *dimView;
@property (nonatomic, assign) BOOL isPanelVisible;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) NSMutableArray<UIButton *> *mapButtons;
@end

@implementation UIOverlay

+ (instancetype)sharedOverlay {
    static UIOverlay *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[UIOverlay alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _mapButtons = [NSMutableArray array];
        _isPanelVisible = NO;
    }
    return self;
}

#pragma mark - 悬浮按钮

- (void)showFloatingButton {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.overlayWindow) return;
        
        // 创建悬浮窗口
        self.overlayWindow = [[UIWindow alloc] initWithFrame:CGRectMake(20, 150, kFloatingBtnSize, kFloatingBtnSize)];
        self.overlayWindow.windowLevel = UIWindowLevelAlert + 100;
        self.overlayWindow.backgroundColor = [UIColor clearColor];
        self.overlayWindow.clipsToBounds = YES;
        self.overlayWindow.layer.cornerRadius = kFloatingBtnSize / 2.0;
        self.overlayWindow.hidden = NO;
        
        // 悬浮按钮
        self.floatingButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.floatingButton.frame = CGRectMake(0, 0, kFloatingBtnSize, kFloatingBtnSize);
        self.floatingButton.backgroundColor = kPrimaryColor;
        self.floatingButton.layer.cornerRadius = kFloatingBtnSize / 2.0;
        self.floatingButton.layer.shadowColor = [UIColor blackColor].CGColor;
        self.floatingButton.layer.shadowOffset = CGSizeMake(0, 2);
        self.floatingButton.layer.shadowOpacity = 0.5;
        self.floatingButton.layer.shadowRadius = 4;
        
        [self.floatingButton setTitle:@"MAP" forState:UIControlStateNormal];
        [self.floatingButton.titleLabel setFont:[UIFont boldSystemFontOfSize:12]];
        [self.floatingButton addTarget:self action:@selector(floatingButtonTapped) forControlEvents:UIControlEventTouchUpInside];
        
        [self.overlayWindow addSubview:self.floatingButton];
        [self.overlayWindow makeKeyAndVisible];
        
        // 添加拖拽手势
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        [self.floatingButton addGestureRecognizer:pan];
    });
}

- (void)hideFloatingButton {
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.overlayWindow setHidden:YES];
        self.overlayWindow = nil;
    });
}

#pragma mark - 拖拽处理

- (void)handlePan:(UIPanGestureRecognizer *)gesture {
    CGPoint translation = [gesture translationInView:gesture.view];
    CGRect frame = self.overlayWindow.frame;
    frame.origin.x += translation.x;
    frame.origin.y += translation.y;
    
    // 限制在屏幕范围内
    CGRect screenBounds = [UIScreen mainScreen].bounds;
    frame.origin.x = MAX(0, MIN(frame.origin.x, screenBounds.size.width - kFloatingBtnSize));
    frame.origin.y = MAX(40, MIN(frame.origin.y, screenBounds.size.height - kFloatingBtnSize));
    
    self.overlayWindow.frame = frame;
    [gesture setTranslation:CGPointZero inView:gesture.view];
}

#pragma mark - 面板显示/隐藏

- (void)floatingButtonTapped {
    if (self.isPanelVisible) {
        [self hidePanel];
    } else {
        [self showPanel];
    }
}

- (void)showPanel {
    UIWindow *keyWindow = nil;
    for (UIWindow *window in [UIApplication sharedApplication].windows) {
        if (window != self.overlayWindow && !window.isHidden) {
            keyWindow = window;
            break;
        }
    }
    if (!keyWindow) return;
    
    self.isPanelVisible = YES;
    
    // 半透明背景
    self.dimView = [[UIView alloc] initWithFrame:keyWindow.bounds];
    self.dimView.backgroundColor = [UIColor colorWithWhite:0 alpha:0.5];
    self.dimView.alpha = 0;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(hidePanel)];
    [self.dimView addGestureRecognizer:tap];
    [keyWindow addSubview:self.dimView];
    
    // 主面板
    CGFloat x = (keyWindow.bounds.size.width - kPanelWidth) / 2;
    CGFloat y = (keyWindow.bounds.size.height - kPanelHeight) / 2;
    self.panelView = [[UIView alloc] initWithFrame:CGRectMake(x, y, kPanelWidth, kPanelHeight)];
    self.panelView.backgroundColor = kDarkBgColor;
    self.panelView.layer.cornerRadius = 16;
    self.panelView.clipsToBounds = YES;
    self.panelView.transform = CGAffineTransformMakeScale(0.8, 0.8);
    self.panelView.alpha = 0;
    [keyWindow addSubview:self.panelView];
    
    [self buildPanelContent];
    
    [UIView animateWithDuration:0.3 animations:^{
        self.dimView.alpha = 1;
        self.panelView.alpha = 1;
        self.panelView.transform = CGAffineTransformIdentity;
    }];
}

- (void)hidePanel {
    self.isPanelVisible = NO;
    [UIView animateWithDuration:0.25 animations:^{
        self.dimView.alpha = 0;
        self.panelView.alpha = 0;
        self.panelView.transform = CGAffineTransformMakeScale(0.8, 0.8);
    } completion:^(BOOL finished) {
        [self.dimView removeFromSuperview];
        [self.panelView removeFromSuperview];
        self.dimView = nil;
        self.panelView = nil;
        [self.mapButtons removeAllObjects];
    }];
}

#pragma mark - 面板内容构建

- (void)buildPanelContent {
    CGFloat padding = 16;
    CGFloat yOffset = 0;
    
    // ---- 标题栏 ----
    UIView *headerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, kPanelWidth, 50)];
    headerView.backgroundColor = kPrimaryColor;
    [self.panelView addSubview:headerView];
    
    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(padding, 10, kPanelWidth - 80, 30)];
    titleLabel.text = @"地图文件替换工具";
    titleLabel.textColor = kTextWhite;
    titleLabel.font = [UIFont boldSystemFontOfSize:18];
    [headerView addSubview:titleLabel];
    
    // 关闭按钮
    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    closeBtn.frame = CGRectMake(kPanelWidth - 50, 5, 40, 40);
    [closeBtn setTitle:@"✕" forState:UIControlStateNormal];
    [closeBtn setTitleColor:kTextWhite forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont systemFontOfSize:20];
    [closeBtn addTarget:self action:@selector(hidePanel) forControlEvents:UIControlEventTouchUpInside];
    [headerView addSubview:closeBtn];
    
    yOffset = 50 + 10;
    
    // ---- 状态标签 ----
    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(padding, yOffset, kPanelWidth - padding * 2, 20)];
    self.statusLabel.textColor = kTextGray;
    self.statusLabel.font = [UIFont systemFontOfSize:12];
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    [self updateStatusLabel];
    [self.panelView addSubview:self.statusLabel];
    
    yOffset += 28;
    
    // ---- 地图按钮列表 ----
    NSArray<MapInfo *> *maps = [[MapManager sharedManager] availableMaps];
    NSInteger currentMap = [[MapManager sharedManager] currentReplacedMapType];
    CGFloat btnHeight = 44;
    CGFloat btnSpacing = 8;
    
    UIScrollView *scrollView = [[UIScrollView alloc] initWithFrame:CGRectMake(0, yOffset, kPanelWidth, kPanelHeight - yOffset - 70)];
    scrollView.showsVerticalScrollIndicator = YES;
    [self.panelView addSubview:scrollView];
    
    CGFloat scrollY = 8;
    
    for (NSInteger i = 0; i < maps.count; i++) {
        MapInfo *info = maps[i];
        
        UIButton *mapBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        mapBtn.frame = CGRectMake(padding, scrollY, kPanelWidth - padding * 2, btnHeight);
        mapBtn.backgroundColor = kCardBgColor;
        mapBtn.layer.cornerRadius = 10;
        mapBtn.layer.borderWidth = 1.5;
        mapBtn.tag = info.mapType;
        
        BOOL isAvailable = [[MapManager sharedManager] isMapResourceAvailable:info.mapType];
        BOOL isCurrentMap = (currentMap == info.mapType);
        
        // 标题文本
        NSString *btnTitle = info.displayName;
        if (isCurrentMap) {
            btnTitle = [NSString stringWithFormat:@"✅ %@ (当前)", info.displayName];
            mapBtn.layer.borderColor = kSuccessColor.CGColor;
        } else if (!isAvailable) {
            btnTitle = [NSString stringWithFormat:@"⚠️ %@ (资源缺失)", info.displayName];
            mapBtn.layer.borderColor = [UIColor colorWithWhite:0.3 alpha:1].CGColor;
        } else {
            mapBtn.layer.borderColor = kPrimaryColor.CGColor;
        }
        
        [mapBtn setTitle:btnTitle forState:UIControlStateNormal];
        [mapBtn setTitleColor:isAvailable ? kTextWhite : kTextGray forState:UIControlStateNormal];
        mapBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
        mapBtn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        mapBtn.contentEdgeInsets = UIEdgeInsetsMake(0, 16, 0, 16);
        mapBtn.enabled = isAvailable;
        
        [mapBtn addTarget:self action:@selector(mapButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
        
        [scrollView addSubview:mapBtn];
        [self.mapButtons addObject:mapBtn];
        
        scrollY += btnHeight + btnSpacing;
    }
    
    scrollView.contentSize = CGSizeMake(kPanelWidth, scrollY);
    
    // ---- 底部恢复按钮 ----
    UIButton *restoreBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    restoreBtn.frame = CGRectMake(padding, kPanelHeight - 56, kPanelWidth - padding * 2, 42);
    restoreBtn.backgroundColor = kWarningColor;
    restoreBtn.layer.cornerRadius = 10;
    [restoreBtn setTitle:@"🔄 恢复原始地图" forState:UIControlStateNormal];
    [restoreBtn setTitleColor:kTextWhite forState:UIControlStateNormal];
    restoreBtn.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    [restoreBtn addTarget:self action:@selector(restoreButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.panelView addSubview:restoreBtn];
}

- (void)updateStatusLabel {
    NSString *paksDir = [[MapManager sharedManager] targetPaksDirectory];
    if (paksDir) {
        self.statusLabel.text = [NSString stringWithFormat:@"目标目录: .../%@", [paksDir lastPathComponent]];
        self.statusLabel.textColor = kSuccessColor;
    } else {
        self.statusLabel.text = @"⚠️ 未找到目标 Paks 目录";
        self.statusLabel.textColor = kWarningColor;
    }
}

#pragma mark - 按钮事件

- (void)mapButtonTapped:(UIButton *)sender {
    MapType type = (MapType)sender.tag;
    MapInfo *info = nil;
    for (MapInfo *m in [[MapManager sharedManager] availableMaps]) {
        if (m.mapType == type) {
            info = m;
            break;
        }
    }
    if (!info) return;
    
    // 弹出确认框
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"确认替换"
        message:[NSString stringWithFormat:@"是否将当前地图替换为:\n%@\n\n文件: %@", info.displayName, info.pakFileName]
        preferredStyle:UIAlertControllerStyleAlert];
    
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    
    [alert addAction:[UIAlertAction actionWithTitle:@"确认替换" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self performMapReplacement:type];
    }]];
    
    UIViewController *topVC = [self topViewController];
    if (topVC) {
        [topVC presentViewController:alert animated:YES completion:nil];
    }
}

- (void)restoreButtonTapped {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"恢复确认"
        message:@"是否恢复原始地图文件？\n将删除替换的文件并恢复备份。"
        preferredStyle:UIAlertControllerStyleAlert];
    
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    
    [alert addAction:[UIAlertAction actionWithTitle:@"恢复" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self performRestore];
    }]];
    
    UIViewController *topVC = [self topViewController];
    if (topVC) {
        [topVC presentViewController:alert animated:YES completion:nil];
    }
}

#pragma mark - 执行操作

- (void)performMapReplacement:(MapType)type {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSError *error = nil;
        BOOL success = [[MapManager sharedManager] replaceMapWithType:type error:&error];
        
        dispatch_async(dispatch_get_main_queue(), ^{
            if (success) {
                [self showToast:@"✅ 地图替换成功！" isError:NO];
                // 刷新面板
                [self hidePanel];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    [self showPanel];
                });
            } else {
                [self showToast:[NSString stringWithFormat:@"❌ %@", error.localizedDescription] isError:YES];
            }
        });
    });
}

- (void)performRestore {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSError *error = nil;
        BOOL success = [[MapManager sharedManager] restoreOriginalMapWithError:&error];
        
        dispatch_async(dispatch_get_main_queue(), ^{
            if (success) {
                [self showToast:@"✅ 已恢复原始地图！" isError:NO];
                [self hidePanel];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    [self showPanel];
                });
            } else {
                [self showToast:[NSString stringWithFormat:@"❌ %@", error.localizedDescription] isError:YES];
            }
        });
    });
}

#pragma mark - Toast 提示

- (void)showToast:(NSString *)message isError:(BOOL)isError {
    UIWindow *keyWindow = nil;
    for (UIWindow *window in [UIApplication sharedApplication].windows) {
        if (window != self.overlayWindow && !window.isHidden) {
            keyWindow = window;
            break;
        }
    }
    if (!keyWindow) return;
    
    UILabel *toast = [[UILabel alloc] init];
    toast.text = message;
    toast.textColor = kTextWhite;
    toast.backgroundColor = isError ? [UIColor colorWithRed:0.8 green:0.2 blue:0.2 alpha:0.95] : [UIColor colorWithRed:0.2 green:0.7 blue:0.3 alpha:0.95];
    toast.font = [UIFont systemFontOfSize:14];
    toast.textAlignment = NSTextAlignmentCenter;
    toast.numberOfLines = 0;
    toast.layer.cornerRadius = 10;
    toast.clipsToBounds = YES;
    
    CGSize size = [message boundingRectWithSize:CGSizeMake(280, CGFLOAT_MAX)
                                       options:NSStringDrawingUsesLineFragmentOrigin
                                    attributes:@{NSFontAttributeName: toast.font}
                                       context:nil].size;
    
    CGFloat toastWidth = MIN(size.width + 40, 300);
    CGFloat toastHeight = size.height + 24;
    toast.frame = CGRectMake((keyWindow.bounds.size.width - toastWidth) / 2,
                              keyWindow.bounds.size.height - 120,
                              toastWidth, toastHeight);
    toast.alpha = 0;
    [keyWindow addSubview:toast];
    
    [UIView animateWithDuration:0.3 animations:^{
        toast.alpha = 1;
    } completion:^(BOOL finished) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [UIView animateWithDuration:0.3 animations:^{
                toast.alpha = 0;
            } completion:^(BOOL finished) {
                [toast removeFromSuperview];
            }];
        });
    }];
}

#pragma mark - 工具方法

- (UIViewController *)topViewController {
    UIViewController *rootVC = [UIApplication sharedApplication].keyWindow.rootViewController;
    return [self topViewControllerFrom:rootVC];
}

- (UIViewController *)topViewControllerFrom:(UIViewController *)vc {
    if ([vc isKindOfClass:[UINavigationController class]]) {
        return [self topViewControllerFrom:[(UINavigationController *)vc visibleViewController]];
    }
    if ([vc isKindOfClass:[UITabBarController class]]) {
        return [self topViewControllerFrom:[(UITabBarController *)vc selectedViewController]];
    }
    if (vc.presentedViewController) {
        return [self topViewControllerFrom:vc.presentedViewController];
    }
    return vc;
}

@end
