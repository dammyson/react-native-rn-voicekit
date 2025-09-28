package com.rnvoicekit

import android.content.Intent
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import com.facebook.react.bridge.*
import com.facebook.react.modules.core.DeviceEventManagerModule
import java.util.Locale

class RnVoicekitModule(reactContext: ReactApplicationContext) :
  NativeRnVoicekitSpec(reactContext) {

  private var recognizer: SpeechRecognizer? = null
  private var recognizerIntent: Intent? = null
  private val context = reactContext

  override fun getName(): String {
    return NAME
  }
  private fun sendEvent(eventName: String, params: WritableMap?) {
    context
      .getJSModule(DeviceEventManagerModule.RCTDeviceEventEmitter::class.java)
      .emit(eventName, params)
  }

  // 👇 all public methods must have override
  override fun isAvailable(promise: Promise) {
    promise.resolve(SpeechRecognizer.isRecognitionAvailable(context))
  }

override fun start(options: ReadableMap?, promise: Promise) {
    if (!SpeechRecognizer.isRecognitionAvailable(context)) {
        promise.reject("E_AVAIL", "Speech recognition not available")
        return
    }

    // Always run on UI thread
    context.runOnUiQueueThread {
        recognizer?.destroy()
        recognizer = SpeechRecognizer.createSpeechRecognizer(context)

        val locale = options?.getString("locale")

        recognizerIntent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
            )
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE,
                locale ?: Locale.getDefault().toString()
            )
        }

        recognizer?.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {
                sendEvent("onSpeechStart", null)
            }

            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {
                sendEvent("onSpeechEnd", null)
            }

         override fun onError(error: Int) {
              val map = Arguments.createMap()
              map.putString("code", "E_RECOG")
              map.putString("message", when (error) {
                  SpeechRecognizer.ERROR_AUDIO -> "Audio recording error"
                  SpeechRecognizer.ERROR_CLIENT -> "Client side error"
                  SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Insufficient permissions"
                  SpeechRecognizer.ERROR_NETWORK -> "Network error"
                  SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Network timeout"
                  SpeechRecognizer.ERROR_NO_MATCH -> "No recognition result matched"
                  SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "RecognitionService busy"
                  SpeechRecognizer.ERROR_SERVER -> "Server error"
                  SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "No speech input"
                  else -> "Unknown error"
              })
              sendEvent("onSpeechError", map)
          }

            override fun onResults(results: Bundle?) {
                val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    ?: arrayListOf()
                val arr = Arguments.fromList(matches)
                val map = Arguments.createMap()
                map.putArray("value", arr)
                sendEvent("onSpeechResults", map)
            }

            override fun onPartialResults(partialResults: Bundle?) {
                val matches = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    ?: arrayListOf()
                val arr = Arguments.fromList(matches)
                val map = Arguments.createMap()
                map.putArray("value", arr)
                sendEvent("onSpeechPartialResults", map)
            }

            override fun onEvent(eventType: Int, params: Bundle?) {}
        })

        recognizer?.startListening(recognizerIntent)
        promise.resolve(null)
    }
}

override fun stop(promise: Promise) {
    context.runOnUiQueueThread {
        try {
            recognizer?.stopListening()
            recognizer?.destroy()
            recognizer = null
            sendEvent("onSpeechEnd", null)
            promise.resolve(null)
        } catch (e: Exception) {
            promise.reject("E_STOP", e.message, e)
        }
    }
}

override fun cancel(promise: Promise) {
    context.runOnUiQueueThread {
        try {
            recognizer?.cancel()
            recognizer?.destroy()
            recognizer = null
            sendEvent("onSpeechEnd", null)
            promise.resolve(null)
        } catch (e: Exception) {
            promise.reject("E_CANCEL", e.message, e)
        }
    }
}



  companion object {
    const val NAME = "RnVoicekit"
  }
}
