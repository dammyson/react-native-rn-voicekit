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

- (NSArray<NSString *> *)supportedEvents {
  return @[
    @"onSpeechStart",
    @"onSpeechEnd",
    @"onSpeechError",
    @"onSpeechResults",
    @"onSpeechPartialResults"
  ];
}

RCT_EXPORT_METHOD(isAvailable:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
{
  resolve(@([SFSpeechRecognizer class] != nil));
}

RCT_EXPORT_METHOD(start:(NSDictionary*)options
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
{
  // Cancel previous task
  if (_task) {
    [_task cancel];
    _task = nil;
  }

  // Configure audio session
  NSError *sessionError = nil;
  AVAudioSession *session = [AVAudioSession sharedInstance];
  [session setCategory:AVAudioSessionCategoryPlayAndRecord
           withOptions:AVAudioSessionCategoryOptionDuckOthers | AVAudioSessionCategoryOptionDefaultToSpeaker
                 error:&sessionError];
  [session setMode:AVAudioSessionModeMeasurement error:&sessionError];
  [session setActive:YES error:&sessionError];
  if (sessionError) {
    reject(@"E_SESSION", @"Audio session error", sessionError);
    return;
  }

  // Setup recognizer
  NSString *localeId = options[@"locale"] ?: @"en-US";
  _recognizer = [[SFSpeechRecognizer alloc] initWithLocale:[NSLocale localeWithLocaleIdentifier:localeId]];
  if (!_recognizer) {
    reject(@"E_RECOG", @"Recognizer not available for locale", nil);
    return;
  }

  _request = [[SFSpeechAudioBufferRecognitionRequest alloc] init];
  _request.shouldReportPartialResults =
    options[@"partialResults"] ? [options[@"partialResults"] boolValue] : YES;

  // Setup engine
  _engine = [[AVAudioEngine alloc] init];
  AVAudioInputNode *node = [_engine inputNode];
  [node removeTapOnBus:0];
  [node installTapOnBus:0
             bufferSize:1024
                 format:[node inputFormatForBus:0]
                  block:^(AVAudioPCMBuffer *buffer, AVAudioTime *when) {
    [_request appendAudioPCMBuffer:buffer];
  }];

  [_engine prepare];
  NSError *error = nil;
  [_engine startAndReturnError:&error];
  if (error) {
    reject(@"E_START", @"Engine start error", error);
    return;
  }

  [self sendEventWithName:@"onSpeechStart" body:nil];

  // ✅ Correct weakSelf placement
  __weak RnVoicekit *weakSelf = self;

  _task = [_recognizer recognitionTaskWithRequest:_request
       resultHandler:^(SFSpeechRecognitionResult* result, NSError* err) {
    if (err) {
      [weakSelf sendEventWithName:@"onSpeechError"
                             body:@{@"code": @"E_RECOG",
                                    @"message": err.localizedDescription ?: @"Unknown error"}];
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
}

RCT_EXPORT_METHOD(stop:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
{
  if (_request) {
    [_request endAudio];
  }
  if (_engine && _engine.isRunning) {
    [_engine stop];
    [[_engine inputNode] removeTapOnBus:0];
  }
  [self sendEventWithName:@"onSpeechEnd" body:nil];
  resolve(nil);
}

RCT_EXPORT_METHOD(cancel:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
{
  if (_task) {
    [_task cancel];
    _task = nil;
  }
  if (_engine && _engine.isRunning) {
    [_engine stop];
    [[_engine inputNode] removeTapOnBus:0];
  }
  [self sendEventWithName:@"onSpeechEnd" body:nil];
  resolve(nil);
}

@end
