package com.example.indian_scam_detector_spike

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugins.GeneratedPluginRegistrant
import com.example.indian_scam_detector.OnnxPlugin
import com.example.indian_scam_detector.OcrPlugin

class MainActivity: FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        GeneratedPluginRegistrant.registerWith(flutterEngine)

        // Register custom plugins
        OnnxPlugin().onAttachedToEngine(
            io.flutter.embedding.engine.plugins.FlutterPlugin.FlutterPluginBinding(
                flutterEngine.dartExecutor.binaryMessenger,
                applicationContext,
                flutterEngine.plugins,
                flutterEngine.renderer,
                flutterEngine.dartExecutor
            )
        )

        OcrPlugin().onAttachedToEngine(
            io.flutter.embedding.engine.plugins.FlutterPlugin.FlutterPluginBinding(
                flutterEngine.dartExecutor.binaryMessenger,
                applicationContext,
                flutterEngine.plugins,
                flutterEngine.renderer,
                flutterEngine.dartExecutor
            )
        )
    }
}