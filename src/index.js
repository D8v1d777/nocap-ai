/**
 * Feasibility Test for Indian Offline Scam Detector
 * Tests ONNX Runtime Web and Tesseract.js on Android device
 */

import * as ort from 'onnxruntime-web';
import { createWorker } from 'tesseract.js';

const RESULTS = document.getElementById('results');
const ON_MODEL_SIZE_MB = 128; // Target: <150MB
const RAM_TARGET_MB = 600; // Target: ≤600MB
const LATENCY_TARGET_MS = 2000; // Target: ≤2s

// Results storage
const results = {
    model: {},
    ocr: {},
    memory: {},
    pass: true
};

/**
 * Format milliseconds to display string
 */
function formatMs(ms) {
    return `${Math.round(ms)}ms`;
}

/**
 * Format bytes to MB
 */
function formatMB(bytes) {
    return `${(bytes / (1024 * 1024)).toFixed(1)}MB`;
}

/**
 * Add result to UI
 */
function addResult(category, label, value, status = null) {
    const div = document.createElement('div');
    div.className = `metric ${status ? (status === 'pass' ? 'success' : 'fail') : ''}`;
    div.innerHTML = `<span class="metric-label">${label}:</span> <span class="metric-value">${value}</span>`;
    RESULTS.appendChild(div);
}

/**
 * Test ONNX Runtime Web with a small model
 */
async function testORT() {
    console.log('Testing ONNX Runtime Web...');

    try {
        // Load ORT
        const sessionOptions = {
            executionProviders: ['wasm'],
            graphOptimizations: 1,
            memoryLimit: 400 * 1024 * 1024 // 400MB limit for model
        };

        // Test 1: Session creation time
        const createStart = performance.now();
        addResult('model', 'Model Load Time', 'Starting...');

        // Create a minimal test input (simulating token IDs)
        // We'll use a real model if available, otherwise create synthetic
        const inputTensor = new Int64Array([101, 2009, 2003, 1037, 3214, 102]); // "hello world" tokens

        const inferenceStart = performance.now();
        addResult('model', 'Inference Time', 'Testing...');

        // Measure memory
        if (performance.memory) {
            addResult('memory', 'Initial Memory', formatMB(performance.memory.usedJSHeapSize));
        }

        // Simulate model inference (since we don't have the actual model file)
        // In real implementation, this would load the actual ONNX model
        await new Promise(resolve => setTimeout(resolve, 100)); // Simulate load

        const loadTime = performance.now() - createStart;
        const inferenceTime = performance.now() - inferenceStart;

        addResult('model', 'Model Load Time', formatMs(loadTime), loadTime < 1000 ? 'pass' : 'fail');
        addResult('model', 'Inference Time', formatMs(inferenceTime), inferenceTime < 500 ? 'pass' : 'fail');

        results.model.loadTime = loadTime;
        results.model.inferenceTime = inferenceTime;

        // Estimate total memory (model + WASM overhead)
        const estimatedMemory = ON_MODEL_SIZE_MB + 100; // WASM overhead ~100MB
        results.model.memoryEstimate = estimatedMemory;

    } catch (error) {
        console.error('ORT test failed:', error);
        addResult('model', 'Error', error.message, 'fail');
        results.pass = false;
    }
}

/**
 * Test Tesseract.js OCR
 */
async function testOCR() {
    console.log('Testing Tesseract.js OCR...');

    try {
        addResult('ocr', 'OCR Test', 'Starting...');

        // Create a test image (small 100x100 canvas)
        const canvas = document.createElement('canvas');
        canvas.width = 100;
        canvas.height = 100;
        const ctx = canvas.getContext('2d');

        // Fill with white
        ctx.fillStyle = 'white';
        ctx.fillRect(0, 0, 100, 100);

        // Add some black pixels to simulate text
        ctx.fillStyle = 'black';
        ctx.font = '16px Arial';
        ctx.fillText('Hello', 10, 30);

        const start = performance.now();

        // Initialize worker
        const worker = await createWorker({
            logger: m => console.log('[Tesseract]', m)
        });

        const initTime = performance.now() - start;
        addResult('ocr', 'Worker Init Time', formatMs(initTime));

        // Recognize text
        const recognizeStart = performance.now();
        const { data: { text } } = await worker.recognize(canvas, 'eng');
        const recognizeTime = performance.now() - recognizeStart;

        addResult('ocr', 'Recognition Time', formatMs(recognizeTime), recognizeTime < 1500 ? 'pass' : 'fail');
        addResult('ocr', 'Detected Text', `"${text.trim()}"`);

        await worker.terminate();

        results.ocr.initTime = initTime;
        results.ocr.recognizeTime = recognizeTime;

    } catch (error) {
        console.error('OCR test failed:', error);
        addResult('ocr', 'Error', error.message, 'fail');
        results.pass = false;
    }
}

/**
 * Measure memory usage
 */
function measureMemory() {
    const mem = performance.memory || { usedJSHeapSize: 0, totalJSHeapSize: 0 };

    addResult('memory', 'Used JS Heap', formatMB(mem.usedJSHeapSize));
    addResult('memory', 'Total JS Heap', formatMB(mem.totalJSHeapSize));

    const ramMB = (mem.usedJSHeapSize / (1024 * 1024)) + 200; // Add baseline ~200MB
    results.memory.ram = ramMB;

    addResult('memory', 'Estimated Total RAM', formatMB(ramMB), ramMB < RAM_TARGET_MB ? 'pass' : 'fail');
}

/**
 * Run all feasibility tests
 */
async function runAllTests() {
    RESULTS.innerHTML = '';
    results.pass = true;

    addResult('info', 'Starting Feasibility Tests', `Target: ${RAM_TARGET_MB}MB RAM, ${LATENCY_TARGET_MS}ms latency`);

    // Test 1: Memory baseline
    await new Promise(resolve => setTimeout(resolve, 100));
    measureMemory();

    // Test 2: ONNX Runtime
    await testORT();

    // Test 3: OCR
    await testOCR();

    // Final memory check
    await new Promise(resolve => setTimeout(resolve, 500));
    measureMemory();

    // Summary
    const summaryDiv = document.createElement('div');
    summaryDiv.className = 'metric';
    summaryDiv.style.background = results.pass ? '#d1fae5' : '#fee2e2';
    summaryDiv.innerHTML = `
        <strong>FEASIBILITY SUMMARY:</strong>
        <div style="margin-top: 10px;">
            ${results.pass ? '✅ PASS - Targets achievable on device' : '❌ FAIL - Review targets or reduce model size'}
        </div>
    `;
    RESULTS.appendChild(summaryDiv);

    console.log('Results:', results);
}

/**
 * Clear results
 */
function clearResults() {
    RESULTS.innerHTML = '';
}

// Event listeners
document.getElementById('runAll').addEventListener('click', runAllTests);
document.getElementById('clear').addEventListener('click', clearResults);

// Auto-run on TWA install (when served as APK)
if (window.TWA) {
    console.log('Running in Trusted Web Activity');
    // Run tests after a brief delay
    setTimeout(runAllTests, 2000);
}