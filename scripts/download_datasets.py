#!/usr/bin/env python3
"""
Download Datasets for Indian Scam Detector

Downloads and prepares training datasets from various sources.
NOTE: Only downloads publicly available datasets. Real scam messages
should be collected from user reports, RBI circulars, police reports.
"""

import os
import sys
import argparse
import logging
import json
import requests
from pathlib import Path

logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)


def download_sms_spam_collection(output_dir: str):
    """Download SMS Spam Collection dataset (English)"""
    try:
        import pandas as pd

        url = "https://archive.ics.uci.edu/ml/machine-learning-databases/00228/smsspamcollection.zip"
        output_path = Path(output_dir) / "sms_spam_collection.csv"

        logger.info(f"Downloading SMS Spam Collection from {url}...")

        # Download and extract
        import zipfile
        import io

        response = requests.get(url)
        response.raise_for_status()

        with zipfile.ZipFile(io.BytesIO(response.content)) as z:
            z.extractall(output_dir)

        # The extracted file is SMSSpamCollection
        extracted = Path(output_dir) / "SMSSpamCollection"
        if extracted.exists():
            # Convert to CSV
            df = pd.read_csv(extracted, sep='\t', names=['label', 'text'])
            df['label'] = df['label'].map({'ham': 'safe', 'spam': 'scam'})
            df['language'] = 'en'
            df.to_csv(output_path, index=False)
            logger.info(f"Saved {len(df)} samples to {output_path}")
            extracted.unlink()  # Remove original
        else:
            logger.warning("SMSSpamCollection not found in archive")

    except Exception as e:
        logger.error(f"Failed to download SMS Spam Collection: {e}")


def download_kaggle_sms_spam(output_dir: str):
    """Download Kaggle SMS Spam dataset (requires kaggle API)"""
    logger.info("Kaggle SMS Spam dataset requires kaggle CLI authentication")
    logger.info("Run: kaggle datasets download -d uciml/sms-spam-collection-dataset")
    logger.info(f"Then extract to {output_dir}")


def create_sample_training_data(output_dir: str):
    """Create sample training data structure"""
    output_path = Path(output_dir)
    output_path.mkdir(parents=True, exist_ok=True)

    # Training data structure
    train_data = {
        "metadata": {
            "description": "Training data for Indian Scam Detector",
            "note": "Replace with real human-written messages from RBI reports, user submissions",
            "classes": ["safe", "suspicious", "scam"],
            "languages": ["en", "hi", "te"],
        },
        "samples": []
    }

    # Validation data structure
    val_data = {
        "metadata": {
            "description": "Validation data for Indian Scam Detector",
        },
        "samples": []
    }

    # Save templates
    with open(output_path / "train_template.json", 'w', encoding='utf-8') as f:
        json.dump(train_data, f, indent=2)

    with open(output_path / "val_template.json", 'w', encoding='utf-8') as f:
        json.dump(val_data, f, indent=2)

    logger.info(f"Created training data templates in {output_dir}")
    logger.info("Fill these with real human-written messages (NO synthetic data)")


def download_indic_corpora(output_dir: str):
    """Download Indic language corpora for language modeling"""
    logger.info("Indic corpora download:")
    logger.info("  AI4Bharat IndicNLP: https://github.com/AI4Bharat/indicnlp_corpus")
    logger.info("  Hindi: https://github.com/AI4Bharat/indicnlp_corpus/tree/master/hindi")
    logger.info("  Telugu: https://github.com/AI4Bharat/indicnlp_corpus/tree/master/telugu")
    logger.info("These are for language modeling, not scam-specific data")


def main():
    parser = argparse.ArgumentParser(description="Download datasets for training")
    parser.add_argument("--output-dir", default="dataset", help="Output directory")
    parser.add_argument("--sms-spam", action="store_true", help="Download SMS Spam Collection")
    parser.add_argument("--create-templates", action="store_true", help="Create training data templates")
    parser.add_argument("--indic-corpora", action="store_true", help="Info on Indic corpora")

    args = parser.parse_args()

    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)

    if args.sms_spam:
        download_sms_spam_collection(str(output_dir))

    if args.create_templates:
        create_sample_training_data(str(output_dir))

    if args.indic_corpora:
        download_indic_corpora(str(output_dir))

    if not any([args.sms_spam, args.create_templates, args.indic_corpora]):
        parser.print_help()
        logger.info("\nExample: python download_datasets.py --output-dir dataset --create-templates")


if __name__ == "__main__":
    main()