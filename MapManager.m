#import "MapManager.h"

// ============================================================
// MapInfo 实现
// ============================================================
@implementation MapInfo

+ (instancetype)infoWithName:(NSString *)name pakFile:(NSString *)pakFile type:(MapType)type {
    MapInfo *info = [[MapInfo alloc] init];
    info.displayName = name;
    info.pakFileName = pakFile;
    info.mapType = type;
    return info;
}

@end

// ============================================================
// MapManager 实现
// ============================================================

static NSString *const kBackupSuffix = @".bak_original";
static NSString *const kCurrentMapKey = @"MapReplacer_CurrentMap";
static NSString *const kResourceSubDir = @"MapReplacerRes";

@interface MapManager ()
@property (nonatomic, strong) NSArray<MapInfo *> *mapList;
@property (nonatomic, copy) NSString *cachedPaksDir;
@end

@implementation MapManager

+ (instancetype)sharedManager {
    static MapManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[MapManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self setupMapList];
    }
    return self;
}

#pragma mark - 地图配置

- (void)setupMapList {
    self.mapList = @[
        [MapInfo infoWithName:@"海岛地图 (Erangel)"
                      pakFile:@"map_baltic_1.36.11.15210.pak"
                         type:MapTypeBaltic],
        
        [MapInfo infoWithName:@"沙漠地图 (Miramar)"
                      pakFile:@"map_desert_1.36.11.15210.pak"
                         type:MapTypeDesert],
        
        [MapInfo infoWithName:@"热带雨林 (Sanhok)"
                      pakFile:@"map_savage_1.36.11.15210.pak"
                         type:MapTypeSavage],
        
        [MapInfo infoWithName:@"雪地地图 (Vikendi)"
                      pakFile:@"map_dihor_1.36.11.15210.pak"
                         type:MapTypeDihor],
        
        [MapInfo infoWithName:@"Livik 地图"
                      pakFile:@"map_livik_1.36.11.15210.pak"
                         type:MapTypeLivik],
        
        [MapInfo infoWithName:@"Karakin 地图"
                      pakFile:@"map_karakin_1.36.11.15210.pak"
                         type:MapTypeKarakin],
    ];
}

- (NSArray<MapInfo *> *)availableMaps {
    return self.mapList;
}

#pragma mark - 路径管理

- (NSString *)targetPaksDirectory {
    if (self.cachedPaksDir) {
        return self.cachedPaksDir;
    }
    
    // 方式1: 通过 NSSearchPathForDirectoriesInDomains 获取当前App的Documents路径
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    if (paths.count > 0) {
        NSString *documentsDir = paths.firstObject;
        NSString *paksDir = [documentsDir stringByAppendingPathComponent:@"ShadowTrackerExtra/Saved/Paks"];
        
        NSFileManager *fm = [NSFileManager defaultManager];
        if ([fm fileExistsAtPath:paksDir]) {
            self.cachedPaksDir = paksDir;
            return paksDir;
        }
    }
    
    // 方式2: 遍历 /var/mobile/Containers/Data/Application/ 查找
    NSString *basePath = @"/var/mobile/Containers/Data/Application";
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *contents = [fm contentsOfDirectoryAtPath:basePath error:nil];
    
    for (NSString *uuid in contents) {
        NSString *paksDir = [NSString stringWithFormat:@"%@/%@/Documents/ShadowTrackerExtra/Saved/Paks", basePath, uuid];
        if ([fm fileExistsAtPath:paksDir]) {
            self.cachedPaksDir = paksDir;
            return paksDir;
        }
    }
    
    return nil;
}

- (NSString *)resourcePaksDirectory {
    // 资源包存放在 /var/mobile/MapReplacerRes/ 目录下
    NSString *resDir = [@"/var/mobile" stringByAppendingPathComponent:kResourceSubDir];
    
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:resDir]) {
        [fm createDirectoryAtPath:resDir withIntermediateDirectories:YES attributes:nil error:nil];
    }
    
    return resDir;
}

#pragma mark - 文件替换操作

- (BOOL)replaceMapWithType:(MapType)mapType error:(NSError **)error {
    NSString *targetDir = [self targetPaksDirectory];
    if (!targetDir) {
        if (error) {
            *error = [NSError errorWithDomain:@"MapReplacer"
                                         code:1001
                                     userInfo:@{NSLocalizedDescriptionKey: @"未找到目标 Paks 目录，请确认游戏已安装并运行过一次"}];
        }
        return NO;
    }
    
    MapInfo *mapInfo = nil;
    for (MapInfo *info in self.mapList) {
        if (info.mapType == mapType) {
            mapInfo = info;
            break;
        }
    }
    
    if (!mapInfo) {
        if (error) {
            *error = [NSError errorWithDomain:@"MapReplacer"
                                         code:1002
                                     userInfo:@{NSLocalizedDescriptionKey: @"无效的地图类型"}];
        }
        return NO;
    }
    
    // 源文件路径 (资源目录中的 pak 文件)
    NSString *srcPath = [[self resourcePaksDirectory] stringByAppendingPathComponent:mapInfo.pakFileName];
    
    NSFileManager *fm = [NSFileManager defaultManager];
    
    // 检查源文件是否存在
    if (![fm fileExistsAtPath:srcPath]) {
        if (error) {
            *error = [NSError errorWithDomain:@"MapReplacer"
                                         code:1003
                                     userInfo:@{NSLocalizedDescriptionKey:
                [NSString stringWithFormat:@"地图资源文件不存在: %@\n请将 pak 文件放入 /var/mobile/MapReplacerRes/ 目录", mapInfo.pakFileName]}];
        }
        return NO;
    }
    
    // 获取目标目录下所有 pak 文件
    NSArray *targetFiles = [fm contentsOfDirectoryAtPath:targetDir error:nil];
    
    for (NSString *fileName in targetFiles) {
        if ([fileName hasSuffix:@".pak"]) {
            NSString *targetFilePath = [targetDir stringByAppendingPathComponent:fileName];
            NSString *backupFilePath = [targetFilePath stringByAppendingString:kBackupSuffix];
            
            // 如果没有备份，先备份原始文件
            if (![fm fileExistsAtPath:backupFilePath]) {
                NSError *copyError = nil;
                [fm copyItemAtPath:targetFilePath toPath:backupFilePath error:&copyError];
                if (copyError) {
                    NSLog(@"[MapReplacer] 备份文件失败: %@", copyError.localizedDescription);
                }
            }
            
            // 删除原始文件
            [fm removeItemAtPath:targetFilePath error:nil];
        }
    }
    
    // 复制新的地图文件到目标目录
    NSString *destPath = [targetDir stringByAppendingPathComponent:mapInfo.pakFileName];
    NSError *copyError = nil;
    BOOL success = [fm copyItemAtPath:srcPath toPath:destPath error:&copyError];
    
    if (!success) {
        if (error) {
            *error = [NSError errorWithDomain:@"MapReplacer"
                                         code:1004
                                     userInfo:@{NSLocalizedDescriptionKey:
                [NSString stringWithFormat:@"文件复制失败: %@", copyError.localizedDescription]}];
        }
        return NO;
    }
    
    // 保存当前替换的地图类型
    [[NSUserDefaults standardUserDefaults] setInteger:mapType forKey:kCurrentMapKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    
    NSLog(@"[MapReplacer] 成功替换地图: %@ -> %@", mapInfo.displayName, destPath);
    return YES;
}

- (BOOL)restoreOriginalMapWithError:(NSError **)error {
    NSString *targetDir = [self targetPaksDirectory];
    if (!targetDir) {
        if (error) {
            *error = [NSError errorWithDomain:@"MapReplacer"
                                         code:2001
                                     userInfo:@{NSLocalizedDescriptionKey: @"未找到目标 Paks 目录"}];
        }
        return NO;
    }
    
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *allFiles = [fm contentsOfDirectoryAtPath:targetDir error:nil];
    
    // 先删除当前的 pak 文件
    for (NSString *fileName in allFiles) {
        if ([fileName hasSuffix:@".pak"] && ![fileName hasSuffix:kBackupSuffix]) {
            NSString *filePath = [targetDir stringByAppendingPathComponent:fileName];
            [fm removeItemAtPath:filePath error:nil];
        }
    }
    
    // 恢复备份文件
    allFiles = [fm contentsOfDirectoryAtPath:targetDir error:nil];
    for (NSString *fileName in allFiles) {
        if ([fileName hasSuffix:kBackupSuffix]) {
            NSString *backupPath = [targetDir stringByAppendingPathComponent:fileName];
            NSString *originalName = [fileName stringByReplacingOccurrencesOfString:kBackupSuffix withString:@""];
            NSString *originalPath = [targetDir stringByAppendingPathComponent:originalName];
            
            [fm moveItemAtPath:backupPath toPath:originalPath error:nil];
        }
    }
    
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kCurrentMapKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    
    NSLog(@"[MapReplacer] 已恢复原始地图文件");
    return YES;
}

- (BOOL)isMapResourceAvailable:(MapType)mapType {
    MapInfo *mapInfo = nil;
    for (MapInfo *info in self.mapList) {
        if (info.mapType == mapType) {
            mapInfo = info;
            break;
        }
    }
    if (!mapInfo) return NO;
    
    NSString *path = [[self resourcePaksDirectory] stringByAppendingPathComponent:mapInfo.pakFileName];
    return [[NSFileManager defaultManager] fileExistsAtPath:path];
}

- (NSInteger)currentReplacedMapType {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:kCurrentMapKey] == nil) {
        return -1;
    }
    return [defaults integerForKey:kCurrentMapKey];
}

@end
