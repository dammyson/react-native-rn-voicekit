#import "RnVoicekit.h"
#import <Speech/Speech.h>
#import <AVFoundation/AVFoundation.h>

@implementation RnVoicekit {
  SFSpeechRecognizer* _recognizer;
  SFSpeechAudioBufferRecognitionRequest* _request;
  SFSpeechRecognitionTask* _task;
  AVAudioEngine* _engine;
}

RCT_EXPORT_MODULE()

#pragma mark - Events

- (NSArray<NSString *> *)supportedEvents {
  return @[
    @"onSpeechStart",
    @"onSpeechEnd",
    @"onSpeechError",
    @"onSpeechResults",
    @"onSpeechPartialResults"
  ];
}

#pragma mark - API

RCT_EXPORT_METHOD(isAvailable:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
{
#if TARGET_OS_SIMULATOR
  resolve(@(NO));
#else
  resolve(@(YES));
#endif
}

RCT_EXPORT_METHOD(start:(NSDictionary*)options
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
{
#if TARGET_OS_SIMULATOR
  [self sendEventWithName:@"onSpeechError"
                     body:@{@"code": @"E_SIM",
                            @"message": @"Speech recognition not supported in iOS Simulator"}];
  resolve(nil);
  return;
#else
  // Configure audio session
  AVAudioSession *session = [AVAudioSession sharedInstance];
  NSError *sessionError = nil;
  [session setCategory:AVAudioSessionCategoryPlayAndRecord
           withOptions:AVAudioSessionCategoryOptionDuckOthers | AVAudioSessionCategoryOptionDefaultToSpeaker
                 error:&sessionError];
  [session setMode:AVAudioSessionModeMeasurement error:&sessionError];
  [session setActive:YES error:&sessionError];
  if (sessionError) {
    reject(@"E_SESSION", @"Audio session error", sessionError);
    return;
  }

  _engine = [[AVAudioEngine alloc] init];
  _request = [[SFSpeechAudioBufferRecognitionRequest alloc] init];
  NSString *localeId = options[@"locale"] ?: @"en-US";
  _recognizer = [[SFSpeechRecognizer alloc] initWithLocale:[NSLocale localeWithLocaleIdentifier:localeId]];
  _request.shouldReportPartialResults =
    options[@"partialResults"] ? [options[@"partialResults"] boolValue] : YES;

  AVAudioInputNode* node = [_engine inputNode];
  [node removeTapOnBus:0];
  [node installTapOnBus:0
             bufferSize:1024
                 format:[node inputFormatForBus:0]
                  block:^(AVAudioPCMBuffer* buffer, AVAudioTime* when) {
    [_request appendAudioPCMBuffer:buffer];
  }];

  [_engine prepare];
  NSError* error;
  [_engine startAndReturnError:&error];
  if (error) {
    reject(@"E_START", @"Engine error", error);
    return;
  }

  [self sendEventWithName:@"onSpeechStart" body:nil];

  __weak typeof(self) weakSelf = self; // ✅ declare outside block
  _task = [_recognizer recognitionTaskWithRequest:_request
       resultHandler:^(SFSpeechRecognitionResult* result, NSError* err) {
    if (err) {
      [weakSelf sendEventWithName:@"onSpeechError"
                             body:@{@"code": @"E_RECOG", @"message": err.localizedDescription}];
      return;
    }
    if (result) {
      if (result.isFinal) {
        [weakSelf sendEventWithName:@"onSpeechResults"
                               body:@{@"value": @[result.bestTranscription.formattedString]}];
        [weakSelf sendEventWithName:@"onSpeechEnd" body:nil];
      } else {
        [weakSelf sendEventWithName:@"onSpeechPartialResults"
                               body:@{@"value": @[result.bestTranscription.formattedString]}];
      }
    }
  }];

  resolve(nil);
#endif
}

RCT_EXPORT_METHOD(stop:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
{
#if !TARGET_OS_SIMULATOR
  if (_request) {
    [_request endAudio];
  }
  if (_engine && _engine.isRunning) {
    [_engine stop];
    [[_engine inputNode] removeTapOnBus:0];
  }
#endif
  [self sendEventWithName:@"onSpeechEnd" body:nil];
  resolve(nil);
}

RCT_EXPORT_METHOD(cancel:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
{
#if !TARGET_OS_SIMULATOR
  if (_task) {
    [_task cancel];
  }
  if (_engine && _engine.isRunning) {
    [_engine stop];
    [[_engine inputNode] removeTapOnBus:0];
  }
#endif
  [self sendEventWithName:@"onSpeechEnd" body:nil];
  resolve(nil);
}

@end
