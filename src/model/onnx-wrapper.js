/**
 * ONNX Runtime Web Wrapper for DistilBERT Multilingual Scam Classifier
 * Handles model loading, tokenization, and inference
 */

import * as ort from 'onnxruntime-web';

export class ScamClassifier {
  constructor() {
    this.session = null;
    this.tokenizer = null;
    this.isLoaded = false;
    this.loadTime = 0;
    this.modelSize = 0;
  }

  /**
   * Initialize the classifier with model path
   * @param {string} modelUrl - URL to the ONNX model file
   * @param {Object} options - Configuration options
   */
  async initialize(modelUrl, options = {}) {
    const startTime = performance.now();

    try {
      // Configure ONNX Runtime Web
      ort.env.wasm.wasmPaths = options.wasmPath || '/ort-wasm/';
      ort.env.wasm.numThreads = options.numThreads || 1;

      // Session options for CPU inference
      const sessionOptions = {
        executionProviders: ['wasm'],
        graphOptimizationLevel: 'all',
        enableCpuMemArena: true,
        enableMemPattern: true,
        executionMode: 'sequential',
      };

      // Load model
      this.session = await ort.InferenceSession.create(modelUrl, sessionOptions);

      // Get model metadata
      const inputInfo = this.session.inputNames.map(name => ({
        name,
        ...this.session.inputMetadata[name]
      }));

      const outputInfo = this.session.outputNames.map(name => ({
        name,
        ...this.session.outputMetadata[name]
      }));

      this.loadTime = performance.now() - startTime;
      this.isLoaded = true;

      // Estimate model size from fetch (if available)
      try {
        const response = await fetch(modelUrl, { method: 'HEAD' });
        this.modelSize = parseInt(response.headers.get('content-length') || '0', 10);
      } catch {
        this.modelSize = 128 * 1024 * 1024; // Default estimate: 128MB
      }

      console.log(`[ScamClassifier] Model loaded in ${this.loadTime.toFixed(1)}ms`);
      console.log(`[ScamClassifier] Inputs:`, inputInfo);
      console.log(`[ScamClassifier] Outputs:`, outputInfo);

      return {
        success: true,
        loadTime: this.loadTime,
        modelSize: this.modelSize,
        inputs: inputInfo,
        outputs: outputInfo
      };

    } catch (error) {
      console.error('[ScamClassifier] Failed to load model:', error);
      this.isLoaded = false;
      return {
        success: false,
        error: error.message,
        loadTime: performance.now() - startTime
      };
    }
  }

  /**
   * Simple BERT tokenizer (WordPiece) for DistilBERT
   * In production, use a proper tokenizer from transformers.js
   */
  tokenize(text, maxLength = 128) {
    // Basic tokenization - in production, load vocab.txt and implement WordPiece
    // This is a simplified version for demonstration
    const tokens = text.toLowerCase()
      .replace(/[^\w\s]/g, ' ')
      .split(/\s+/)
      .filter(t => t.length > 0);

    // Map to vocabulary indices (simplified - real implementation needs vocab)
    const vocab = this.getBasicVocab();
    const inputIds = tokens.map(t => vocab[t] || vocab['[UNK]'] || 100);
    const attentionMask = inputIds.map(() => 1);

    // Pad or truncate
    const padToken = vocab['[PAD]'] || 0;
    const clsToken = vocab['[CLS]'] || 101;
    const sepToken = vocab['[SEP]'] || 102;

    let finalIds = [clsToken, ...inputIds.slice(0, maxLength - 2), sepToken];
    let finalMask = [1, ...attentionMask.slice(0, maxLength - 2), 1];

    // Pad to maxLength
    while (finalIds.length < maxLength) {
      finalIds.push(padToken);
      finalMask.push(0);
    }

    return {
      input_ids: new Int64Array(finalIds.slice(0, maxLength)),
      attention_mask: new Int64Array(finalMask.slice(0, maxLength))
    };
  }

  /**
   * Basic vocabulary for demo - replace with actual vocab.txt in production
   */
  getBasicVocab() {
    // Minimal vocab for common scam-related words
    // In production, load from vocab.txt file
    return {
      '[PAD]': 0,
      '[UNK]': 100,
      '[CLS]': 101,
      '[SEP]': 102,
      '[MASK]': 103,
      'hello': 7592,
      'world': 3899,
      'scam': 10000,
      'fraud': 10001,
      'upi': 10002,
      'otp': 10003,
      'bank': 10004,
      'account': 10005,
      'credit': 10006,
      'debit': 10007,
      'transfer': 10008,
      'urgent': 10009,
      'verify': 10010,
      'kyc': 10011,
      'aadhaar': 10012,
      'pan': 10013,
      'loan': 10014,
      'job': 10015,
      'offer': 10016,
      'click': 10017,
      'link': 10018,
      'bit.ly': 10019,
      'tinyurl': 10020,
      'money': 10021,
      'cash': 10022,
      'prize': 10023,
      'winner': 10024,
      'congratulations': 10025,
      'immediate': 10026,
      'action': 10027,
      'required': 10028,
      'suspended': 10029,
      'blocked': 10030,
      'refund': 10031,
      'tax': 10032,
      'income': 10033,
      'government': 10034,
      'official': 10035,
      'police': 10036,
      'court': 10037,
      'legal': 10038,
      'notice': 10039,
      'case': 10040,
      'filed': 10041,
      'against': 10042,
      'you': 10043,
      'your': 10044,
      'account': 10005,
      'has': 10045,
      'been': 10046,
      'credited': 10047,
      'debited': 10048,
      'rs': 10049,
      'inr': 10050,
      'amount': 10051,
      'transaction': 10052,
      'reference': 10053,
      'number': 10054,
      'date': 10055,
      'time': 10056,
      'please': 10057,
      'contact': 10058,
      'call': 10059,
      'whatsapp': 10060,
      'message': 10061,
      'forward': 10062,
      'share': 10063,
      'download': 10064,
      'install': 10065,
      'app': 10066,
      'update': 10067,
      'security': 10068,
      'alert': 10069,
      'warning': 10070,
      'suspicious': 10071,
      'activity': 10072,
      'detected': 10073,
      'unusual': 10074,
      'login': 10075,
      'password': 10076,
      'pin': 10077,
      'cvv': 10078,
      'expiry': 10079,
      'card': 10080,
      'atm': 10081,
      'netbanking': 10082,
      'mobile': 10083,
      'banking': 10084
    };
  }

  /**
   * Run inference on input text
   * @param {string} text - Input text to classify
   * @returns {Promise<Object>} Classification results
   */
  async classify(text) {
    if (!this.isLoaded || !this.session) {
      throw new Error('Model not loaded. Call initialize() first.');
    }

    const startTime = performance.now();

    try {
      // Tokenize input
      const tokens = this.tokenize(text);

      // Create input tensors
      const inputIds = new ort.Tensor('int64', tokens.input_ids, [1, tokens.input_ids.length]);
      const attentionMask = new ort.Tensor('int64', tokens.attention_mask, [1, tokens.attention_mask.length]);

      // Run inference
      const feeds = {
        input_ids: inputIds,
        attention_mask: attentionMask
      };

      const results = await this.session.run(feeds);

      // Get output (logits)
      const outputName = this.session.outputNames[0];
      const logits = results[outputName].data;

      // Apply softmax to get probabilities
      const probs = this.softmax(logits);

      // Class labels: 0=Safe, 1=Suspicious, 2=Scam
      const classes = ['Safe', 'Suspicious', 'Scam'];
      const predictions = classes.map((label, i) => ({
        label,
        probability: probs[i],
        confidence: probs[i]
      }));

      // Sort by probability
      predictions.sort((a, b) => b.probability - a.probability);

      const inferenceTime = performance.now() - startTime;

      return {
        success: true,
        verdict: predictions[0].label,
        confidence: predictions[0].probability,
        allPredictions: predictions,
        inferenceTime,
        inputTokens: tokens.input_ids.length
      };

    } catch (error) {
      console.error('[ScamClassifier] Inference failed:', error);
      return {
        success: false,
        error: error.message,
        inferenceTime: performance.now() - startTime
      };
    }
  }

  /**
   * Softmax function for probability distribution
   */
  softmax(logits) {
    const maxLogit = Math.max(...logits);
    const expLogits = logits.map(l => Math.exp(l - maxLogit));
    const sumExp = expLogits.reduce((a, b) => a + b, 0);
    return expLogits.map(e => e / sumExp);
  }

  /**
   * Get model info
   */
  getInfo() {
    return {
      isLoaded: this.isLoaded,
      loadTime: this.loadTime,
      modelSize: this.modelSize,
      modelSizeMB: (this.modelSize / (1024 * 1024)).toFixed(1)
    };
  }

  /**
   * Cleanup resources
   */
  dispose() {
    if (this.session) {
      this.session.release();
      this.session = null;
    }
    this.isLoaded = false;
  }
}

// Singleton instance for app-wide use
let classifierInstance = null;

export async function getClassifier(modelUrl, options) {
  if (!classifierInstance) {
    classifierInstance = new ScamClassifier();
    await classifierInstance.initialize(modelUrl, options);
  }
  return classifierInstance;
}

export function releaseClassifier() {
  if (classifierInstance) {
    classifierInstance.dispose();
    classifierInstance = null;
  }
}