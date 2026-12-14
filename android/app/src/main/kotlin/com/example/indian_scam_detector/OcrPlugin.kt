package com.example.indian_scam_detector

import android.content.Context
import android.content.res.AssetManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.SystemClock
import android.util.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.util.concurrent.Executors

/**
 * OCR Plugin for Flutter using Google ML Kit Text Recognition
 * Supports English, Hindi (Devanagari), and Telugu
 */
class OcrPlugin : FlutterPlugin, MethodCallHandler {
    private var context: Context? = null
    private var channel: MethodChannel? = null

    private var latinRecognizer: TextRecognizer? = null
    private var devanagariRecognizer: TextRecognizer? = null
    // Telugu not directly supported in ML Kit, would need custom model

    private val executor = Executors.newSingleThreadExecutor()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        val messenger = binding.binaryMessenger

        channel = MethodChannel(messenger, "indian_scam_detector/ocr")
        channel?.setMethodCallHandler(this)

        // Initialize recognizers
        initializeRecognizers()
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        closeRecognizers()
        executor.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        executor.execute {
            try {
                when (call.method) {
                    "initialize" -> initializeOcr(call, result)
                    "recognize" -> recognizeFromBytes(call, result)
                    "recognizeFromFile" -> recognizeFromFile(call, result)
                    "dispose" -> {
                        closeRecognizers()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                Log.e("OcrPlugin", "Error: ${e.message}", e)
                result.error("OCR_ERROR", e.message, null)
            }
        }
    }

    private fun initializeRecognizers() {
        val ctx = context ?: return
        try {
            // Latin (English) recognizer
            latinRecognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)

            // Devanagari (Hindi) recognizer
            devanagariRecognizer = TextRecognition.getClient(DevanagariTextRecognizerOptions.Builder().build())

            Log.i("OcrPlugin", "Recognizers initialized")
        } catch (e: Exception) {
            Log.e("OcrPlugin", "Failed to initialize recognizers", e)
        }
    }

    private fun initializeOcr(call: MethodCall, result: Result) {
        val tessDataPath = call.argument<String>("tessDataPath") ?: "tessdata"
        val languages = call.argument<List<String>>("languages") ?: listOf("eng")

        // ML Kit doesn't use tessdata path, but we can note which languages are requested
        val supportedLangs = mutableListOf<String>()
        if (languages.contains("eng")) supportedLangs.add("eng")
        if (languages.contains("hin")) supportedLangs.add("hin")
        // Telugu not natively supported in ML Kit

        // Copy any custom trained data if needed
        copyTessDataIfNeeded(tessDataPath)

        result.success(mapOf(
            "success" to true,
            "loadedLanguages" to supportedLangs
        ))
    }

    private fun copyTessDataIfNeeded(tessDataPath: String) {
        val ctx = context ?: return
        val assets = ctx.assets

        // Check if we have custom trained data in assets
        try {
            val files = assets.list(tessDataPath)
            if (files != null && files.isNotEmpty()) {
                val destDir = File(ctx.filesDir, "tessdata")
                if (!destDir.exists()) destDir.mkdirs()

                for (fileName in files) {
                    val destFile = File(destDir, fileName)
                    if (!destFile.exists()) {
                        assets.open("$tessDataPath/$fileName").use { input ->
                            destFile.outputStream().use { output ->
                                input.copyTo(output)
                            }
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.w("OcrPlugin", "No custom tessdata found: ${e.message}")
        }
    }

    private fun recognizeFromBytes(call: MethodCall, result: Result) {
        val imageBytes = call.argument<ByteArray>("imageBytes")
        val language = call.argument<String>("language") ?: "eng"
        val rotationDegrees = call.argument<Int>("rotationDegrees") ?: 0

        if (imageBytes == null || imageBytes.isEmpty()) {
            result.error("INVALID_INPUT", "Image bytes are empty", null)
            return
        }

        val startTime = SystemClock.elapsedRealtime()

        try {
            // Decode bitmap
            val bitmap = BitmapFactory.decodeByteArray(imageBytes, 0, imageBytes.size)
            if (bitmap == null) {
                result.error("DECODE_FAILED", "Failed to decode image", null)
                return
            }

            // Apply rotation if needed
            val rotatedBitmap = if (rotationDegrees != 0) {
                rotateBitmap(bitmap, rotationDegrees.toFloat())
            } else bitmap

            // Create input image
            val inputImage = InputImage.fromBitmap(rotatedBitmap, 0)

            // Select recognizer based on language
            val recognizer = when (language) {
                "hin" -> devanagariRecognizer
                else -> latinRecognizer
            }

            if (recognizer == null) {
                result.error("RECOGNIZER_NOT_AVAILABLE", "Recognizer for $language not available", null)
                return
            }

            // Process image
            val task = recognizer.process(inputImage)
            task.addOnSuccessListener { mlText ->
                val text = mlText.text
                val confidence = calculateAverageConfidence(mlText)

                val processingTimeMs = SystemClock.elapsedRealtime() - startTime

                result.success(mapOf(
                    "success" to true,
                    "text" to text,
                    "confidence" to confidence,
                    "processingTimeMs" to processingTimeMs,
                    "detectedLanguage" to language
                ))
            }.addOnFailureListener { e ->
                val processingTimeMs = SystemClock.elapsedRealtime() - startTime
                result.success(mapOf(
                    "success" to false,
                    "text" to "",
                    "confidence" to 0.0,
                    "processingTimeMs" to processingTimeMs,
                    "error" to e.message
                ))
            }
        } catch (e: Exception) {
            val processingTimeMs = SystemClock.elapsedRealtime() - startTime
            Log.e("OcrPlugin", "Recognition failed", e)
            result.success(mapOf(
                "success" to false,
                "text" to "",
                "confidence" to 0.0,
                "processingTimeMs" to processingTimeMs,
                "error" to e.message
            ))
        }
    }

    private fun recognizeFromFile(call: MethodCall, result: Result) {
        val filePath = call.argument<String>("filePath") ?: ""
        val language = call.argument<String>("language") ?: "eng"

        if (filePath.isEmpty()) {
            result.error("INVALID_INPUT", "File path is empty", null)
            return
        }

        val file = File(filePath)
        if (!file.exists()) {
            result.error("FILE_NOT_FOUND", "File does not exist: $filePath", null)
            return
        }

        val imageBytes = file.readBytes()
        recognizeFromBytes(
            MethodCall("recognize", mapOf(
                "imageBytes" to imageBytes,
                "language" to language
            )),
            result
        )
    }

    private fun rotateBitmap(bitmap: Bitmap, degrees: Float): Bitmap {
        val matrix = android.graphics.Matrix()
        matrix.postRotate(degrees)
        return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
    }

    private fun calculateAverageConfidence(mlText: com.google.mlkit.vision.text.Text): Double {
        var totalConfidence = 0.0
        var count = 0

        for (block in mlText.textBlocks) {
            for (line in block.lines) {
                for (element in line.elements) {
                    totalConfidence += element.confidence
                    count++
                }
            }
        }

        return if (count > 0) totalConfidence / count else 0.0
    }

    private fun closeRecognizers() {
        latinRecognizer?.close()
        devanagariRecognizer?.close()
        latinRecognizer = null
        devanagariRecognizer = null
    }
}