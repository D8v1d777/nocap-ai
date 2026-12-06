# Feasibility Spike - Real Measurements

**Run these instructions on your Android phone to verify WASM targets.**

---

## ⚠️ IMPORTANT: This is a Manual Process

Since I cannot run the test on a physical device from this environment, you need to:

1. **Run the Python script** to download/quantize a real model
2. **Serve the HTML page** locally on your computer
3. **Access from your phone** via same WiFi/USB-tether
4. **Record actual measurements** from your device

---

## Step 1: Download and Quantize a Tiny Model

Open terminal/CMD, run:

```bash
cd /home/D/indian-scam-detector
python3 scripts/download_and_quantize.py --model distilbert-base-uncased
```

**Expected output:**
- Model: `models/scams-detector_quantized.onnx` (~35-50MB)
- This is a SST-2 sentiment classifier (not scam-specific), but proves ONNX runtime works
- **Actual size from your device will be MEASURED**

**Required Python packages:**
```bash
pip install transformers torch onnx onnxruntime optimum
```

---

## Step 2: Get the Model File

After running the script:
- **File**: `models/scams-detector_quantized.onnx`
- **Actual size**: Check with `ls -la models/` or click "Check Model Size" on the test page
- **Status**: MEASURED, not estimated

---

## Step 3: Serve the Test Page

Option A - npm http-server:
```bash
npm install -g http-server
http-server . -p 8080
```

Option B - Python server:
```bash
python3 -m http.server 8080
```

**Find your IP:**
```bash
# Linux/Mac
hostname -I | awk '{print $1}'
# Windows
ipconfig | findstr IPv4
```

---

## Step 4: Access on Your Phone

1. Connect phone to same WiFi or use USB tethering
2. On phone, visit: `http://YOUR_IP:8080/feasibility-test.html`
3. Allow it to load CDN scripts (onnxruntime-web, tesseract.js)
4. **Allow camera/gallery permissions** if prompted

---

## Step 5: Run Measurements

On the page, click **"Run Full Benchmark"**:

### What Gets Measured:
1. **Model Load Time** - Cold start WASM session creation
2. **Inference Latency** - Average of 20 runs (95th percentile)
3. **Memory Usage** - performance.memory readings
4. **OCR Times** - English, Hindi, Telugu sample text

### Sample Images Used:
- **English**: "URGENT: Your UPI transfer failed..." (scam type)
- **Hindi**: Devanagari text message (scam type)
- **Telugu**: Telugu script message (scam type)

---

## Step 6: Record Results

The page auto-fills this table - copy it and send back:

```
| Metric | Measurement | Target | Status |
|--------|-------------|--------|--------|
| Model Size | ____ MB | <150MB | ☐ Pass ☐ Fail |
| RAM Usage | ____ MB | ≤600MB | ☐ Pass ☐ Fail |
| Inference Latency | ____ ms | <800ms | ☐ Pass ☐ Fail |
| English OCR | ____ ms | - | MEASURED |
| Hindi OCR | ____ ms | - | MEASURED |
| Telugu OCR | ____ ms | - | MEASURED |
| Total Pipeline | ____ ms | ≤2000ms | ☐ Pass ☐ Fail |
```

---

## Status Legend

- **MEASURED**: Actual value from device (user-reported)
- **ESTIMATED**: Approximate value (from docs/README)
- **TARGET**: Required threshold for Phase 1

---

## If Targets Fail

| Failed Target | Proposed Fix |
|---------------|--------------|
| **Memory > 600MB** | Reduce to MiniLM or 4-bit quantization |
| **Latency > 800ms** | Use native ONNX Runtime Mobile (not WASM) |
| **Model Size > 150MB** | Prune DistilBERT layers, use 4-bit quant |
| **Pipeline > 2s** | Cache OCR worker, rules-only fast path |

---

## Next Step After Your Report

Once you provide measurements, I will:
1. Calculate whether Phase 1 is feasible on your device
2. Recommend adjustments if needed
3. Begin English MVP implementation

**Send me your measurement results when ready!**