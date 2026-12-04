#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface QwenRunner : NSObject
- (void)cancel;
+ (uint64_t)availableMemory;
- (void)generateWithPath:(NSString *)path
                    text:(NSString *)text
                template:(NSString *)templateName
             memoryFloor:(uint64_t)memoryFloor
          contextTokens:(int)contextTokens
              completion:(void (^)(NSString * _Nullable, NSError * _Nullable))completion;
@end
NS_ASSUME_NONNULL_END
