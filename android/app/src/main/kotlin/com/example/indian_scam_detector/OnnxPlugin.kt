package com.example.indian_scam_detector

import android.content.Context
import android.content.res.AssetManager
import android.os.SystemClock
import android.util.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import org.tensorflow.lite.Interpreter
import org.tensorflow.lite.gpu.GpuDelegate
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.Executors

/**
 * ONNX Runtime Plugin for Flutter
 * Provides platform channel for ONNX model inference on Android
 */
class OnnxPlugin : FlutterPlugin, MethodCallHandler {
    private var context: Context? = null
    private var channel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null

    private var interpreter: Interpreter? = null
    private var isModelLoaded = false
    private var modelPath: String? = null
    private var modelSizeBytes = 0L
    private var lastLoadTimeMs = 0.0
    private var lastInferenceTimeMs = 0.0
    private var peakMemoryBytes = 0L

    private val executor = Executors.newSingleThreadExecutor()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        val messenger: BinaryMessenger = binding.binaryMessenger

        channel = MethodChannel(messenger, "indian_scam_detector/onnx")
        channel?.setMethodCallHandler(this)

        eventChannel = EventChannel(messenger, "indian_scam_detector/onnx_progress")
        eventChannel?.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
            }
            override fun onCancel(arguments: Any?) {
                eventSink = nil
            }
        })
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        eventChannel?.setStreamHandler(null)
        eventChannel = null
        closeModel()
        executor.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        executor.execute {
            try {
                when (call.method) {
                    "initialize" -> initializeModel(call, result)
                    "runInference" -> runInference(call, result)
                    "tokenize" -> tokenizeText(call, result)
                    "dispose" -> {
                        closeModel()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                Log.e("OnnxPlugin", "Error: ${e.message}", e)
                result.error("ONNX_ERROR", e.message, null)
            }
        }
    }

    private fun initializeModel(call: MethodCall, result: Result) {
        val modelAssetPath = call.argument<String>("modelPath") ?: "models/distilbert_int8.onnx"
        val maxSeqLength = call.argument<Int>("maxSequenceLength") ?: 128

        sendProgress(0.1, "Loading model from assets...")

        try {
            val startTime = SystemClock.elapsedRealtime()

            // Copy model from assets to files directory
            val modelFile = copyModelFromAssets(modelAssetPath)
            modelPath = modelFile.absolutePath
            modelSizeBytes = modelFile.length()

            // Load TensorFlow Lite model (ONNX converted to TFLite)
            val options = Interpreter.Options()
            options.setNumThreads(4)
            // options.addDelegate(GpuDelegate()) // Optional: GPU acceleration

            interpreter = Interpreter(modelFile, options)
            isModelLoaded = true

            lastLoadTimeMs = (SystemClock.elapsedRealtime() - startTime).toDouble()
            peakMemoryBytes = getPeakMemoryBytes()

            sendProgress(1.0, "Model loaded successfully")

            result.success(mapOf(
                "success" to true,
                "modelLoaded" to true,
                "modelSizeBytes" to modelSizeBytes,
                "loadTimeMs" to lastLoadTimeMs
            ))

            Log.i("OnnxPlugin", "Model loaded: ${modelFile.absolutePath} (${modelSizeBytes / 1024 / 1024}MB) in ${lastLoadTimeMs}ms")
        } catch (e: Exception) {
            Log.e("OnnxPlugin", "Failed to load model", e)
            result.success(mapOf(
                "success" to false,
                "modelLoaded" to false,
                "modelSizeBytes" to 0,
                "loadTimeMs" to 0.0,
                "error" to e.message
            ))
        }
    }

    private fun copyModelFromAssets(assetPath: String): File {
        val context = this.context ?: throw IllegalStateException("Context not available")
        val assets: AssetManager = context.assets
        val file = File(context.filesDir, "distilbert_int8.tflite")

        if (file.exists() && file.length() > 0) {
            return file
        }

        var inputStream: InputStream? = null
        var outputStream: FileOutputStream? = null

        try {
            inputStream = assets.open(assetPath)
            outputStream = FileOutputStream(file)

            val buffer = ByteArray(8192)
            var len: Int
            while (inputStream.read(buffer).also { len = it } != -1) {
                outputStream.write(buffer, 0, len)
            }
            outputStream.flush()
        } finally {
            inputStream?.close()
            outputStream?.close()
        }

        return file
    }

    private fun runInference(call: MethodCall, result: Result) {
        if (!isModelLoaded || interpreter == null) {
            result.error("NOT_INITIALIZED", "Model not loaded", null)
            return
        }

        val inputIds = call.argument<List<Int>>("inputIds") ?: emptyList()
        val attentionMask = call.argument<List<Int>>("attentionMask") ?: emptyList()

        if (inputIds.size != attentionMask.size) {
            result.error("INVALID_INPUT", "Input IDs and attention mask must have same length", null)
            return
        }

        val startTime = SystemClock.elapsedRealtime()

        try {
            // Prepare input tensors
            val inputBuffer = ByteBuffer.allocateDirect(4 * inputIds.size * 2).order(ByteOrder.nativeOrder())
            for (i in inputIds.indices) {
                inputBuffer.putInt(inputIds[i])
                inputBuffer.putInt(attentionMask[i])
            }
            inputBuffer.rewind()

            // Prepare output buffer (3 classes: Safe, Suspicious, Scam)
            val outputBuffer = ByteBuffer.allocateDirect(4 * 3).order(ByteOrder.nativeOrder())

            // Run inference
            val inputs = arrayOf<Any>(inputBuffer)
            val outputs = arrayOf<Any>(outputBuffer)
            interpreter?.runForMultipleInputsOutputs(inputs, mapOf(0 to outputBuffer))

            outputBuffer.rewind()
            val logits = FloatArray(3)
            for (i in 0..2) {
                logits[i] = outputBuffer.getFloat()
            }

            lastInferenceTimeMs = (SystemClock.elapsedRealtime() - startTime).toDouble()
            peakMemoryBytes = maxOf(peakMemoryBytes, getPeakMemoryBytes())

            result.success(mapOf(
                "success" to true,
                "logits" to logits.toList(),
                "inferenceTimeMs" to lastInferenceTimeMs,
                "peakMemoryBytes" to peakMemoryBytes
            ))
        } catch (e: Exception) {
            Log.e("OnnxPlugin", "Inference failed", e)
            result.success(mapOf(
                "success" to false,
                "logits" to emptyList(),
                "inferenceTimeMs" to (SystemClock.elapsedRealtime() - startTime).toDouble(),
                "peakMemoryBytes" to peakMemoryBytes,
                "error" to e.message
            ))
        }
    }

    private fun tokenizeText(call: MethodCall, result: Result) {
        // Simple tokenization - in production, use proper BERT tokenizer
        val text = call.argument<String>("text") ?: ""
        val maxLength = call.argument<Int>("maxLength") ?: 128

        // This is a placeholder - real implementation would use WordPiece tokenizer
        // For now, return dummy token IDs
        val tokens = text.toLowerCase()
            .replace(Regex("[^\\w\\s]"), " ")
            .split("\\s+")
            .filter { it.isNotEmpty() }
            .take(maxLength - 2)

        // Simple hash-based token IDs (placeholder)
        val inputIds = mutableListOf<Int>()
        val attentionMask = mutableListOf<Int>()

        // [CLS] token
        inputIds.add(101)
        attentionMask.add(1)

        for (token in tokens) {
            val hash = token.hashCode().abs() % 30000 + 1000
            inputIds.add(hash)
            attentionMask.add(1)
        }

        // [SEP] token
        inputIds.add(102)
        attentionMask.add(1)

        // Pad to maxLength
        while (inputIds.size < maxLength) {
            inputIds.add(0) // [PAD]
            attentionMask.add(0)
        }

        result.success(mapOf(
            "success" to true,
            "inputIds" to inputIds,
            "attentionMask" to attentionMask
        ))
    }

    private fun closeModel() {
        interpreter?.close()
        interpreter = null
        isModelLoaded = false
    }

    private fun getPeakMemoryBytes(): Long {
        val runtime = Runtime.getRuntime()
        return (runtime.totalMemory() - runtime.freeMemory())
    }

    private fun sendProgress(progress: Double, message: String) {
        eventSink?.success(mapOf(
            "progress" to progress,
            "message" to message
        ))
    }
}