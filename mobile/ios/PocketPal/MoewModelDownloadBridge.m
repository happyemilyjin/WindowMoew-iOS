#import <React/RCTBridgeModule.h>
#import <React/RCTEventEmitter.h>

@interface RCT_EXTERN_MODULE(MoewModelDownload, RCTEventEmitter)
RCT_EXTERN_METHOD(begin:(RCTPromiseResolveBlock)resolve rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(beginModel:(NSString *)modelId resolve:(RCTPromiseResolveBlock)resolve rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(status:(RCTPromiseResolveBlock)resolve rejecter:(RCTPromiseRejectBlock)reject)
RCT_EXTERN_METHOD(cancel)
RCT_EXTERN_METHOD(setLook:(NSString *)skin head:(double)head eyes:(double)eyes)
RCT_EXTERN_METHOD(setLanguage:(NSString *)code)
@end
