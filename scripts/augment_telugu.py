#!/usr/bin/env python3
"""
Telugu Data Augmentation for Indian Scam Detector

Augments Telugu training data using translation and paraphrasing.
IMPORTANT: Only use on human-written base data, never create synthetic from scratch.
"""

import json
import argparse
import logging
from pathlib import Path
from typing import List, Dict

logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)


# Common Telugu scam patterns for validation
TELUGU_SCAM_PATTERNS = {
    'upi_fraud': [
        'ఉపిఐ', 'ఖాతా', 'జమా', 'ట్రాన్స్ఫర్', 'ఓటీపి', 'పిన్', 'చెల్లించండి'
    ],
    'fake_kyc': [
        'కెవైసీ', 'అప్‌డేట్', 'వెరిఫై', 'ఆధార్', 'లింక్', 'ప్యాన్'
    ],
    'digital_arrest': [
        'డిజిటల్', 'అరెస్ట్', 'సీబిఐ', 'కేసు', 'నోటిసు', 'న్యాయాలయము', 'పুলీసు'
    ],
    'phishing_link': [
        'లింక్', 'క్లిక్', 'చేయి', 'ధృవీకరించండి', 'వెబ్‌సైట్'
    ],
    'loan_scam': [
        'ఋణం', 'తత్కాలిక', 'అనుమతించిన', 'డాక్యుమెంట్‌లు', 'కమ్మి'
    ],
    'job_scam': [
        'ఉద్యోగం', 'ఇల్లు', 'నుండి', 'పని', 'రోజు', 'ఆదాయం', 'డేటా ఎంట్రీ'
    ],
    'prize_scam': [
        'అభినందనలు', 'విజేత', 'గెలుపు', 'పురస్కారం', 'లాటరీ', 'దావా'
    ]
}


def load_human_data(input_path: str) -> List[Dict]:
    """Load human-written Telugu data"""
    with open(input_path, 'r', encoding='utf-8') as f:
        data = json.load(f)

    if isinstance(data, list):
        return data
    elif isinstance(data, dict) and 'samples' in data:
        return data['samples']
    return []


def validate_telugu_text(text: str) -> bool:
    """Validate that text contains Telugu script"""
    # Check for Telugu Unicode range
    telugu_chars = sum(1 for c in text if 'ఀ' <= c <= '౿')
    total_chars = len(text.replace(' ', ''))
    return telugu_chars > 0 and (telugu_chars / max(total_chars, 1)) > 0.3


def categorize_telugu_scam(text: str) -> str:
    """Categorize Telugu scam message"""
    text_lower = text.lower()
    for category, keywords in TELUGU_SCAM_PATTERNS.items():
        if any(kw in text_lower for kw in keywords):
            return category
    return 'other'


def translate_to_telugu(text: str, src_lang: str = 'en') -> str:
    """
    Placeholder for translation.
    In production, use a proper translation API or model.
    For now, returns the original text with a note.
    """
    logger.warning("Translation not implemented - use proper translation service")
    return text


def paraphrase_telugu(text: str) -> List[str]:
    """
    Generate paraphrases of Telugu text.
    In production, use a Telugu paraphrasing model.
    """
    logger.warning("Paraphrasing not implemented - use Telugu paraphrasing model")
    return [text]


def augment_telugu_data(
    input_path: str,
    output_path: str,
    target_samples: int = 1000,
    use_translation: bool = False,
    use_paraphrase: bool = False
):
    """Augment Telugu training data"""

    # Load existing human data
    human_data = load_human_data(input_path)
    telugu_samples = [s for s in human_data if s.get('language') == 'te']

    logger.info(f"Loaded {len(telugu_samples)} human-written Telugu samples")

    if len(telugu_samples) == 0:
        logger.error("No Telugu samples found in input data")
        return

    # Validate existing samples
    valid_samples = []
    for sample in telugu_samples:
        if validate_telugu_text(sample.get('text', '')):
            valid_samples.append(sample)
        else:
            logger.warning(f"Sample may not be Telugu: {sample.get('text', '')[:50]}...")

    logger.info(f"Valid Telugu samples: {len(valid_samples)}")

    # Categorize
    categories = {}
    for sample in valid_samples:
        cat = categorize_telugu_scam(sample['text'])
        if cat not in categories:
            categories[cat] = []
        categories[cat].append(sample)

    for cat, samples in categories.items():
        logger.info(f"  {cat}: {len(samples)} samples")

    # Augmentation strategy
    augmented = list(valid_samples)

    if use_translation:
        # Translate from English/Hindi human data
        en_samples = [s for s in human_data if s.get('language') == 'en' and s['label'] == 'scam']
        hi_samples = [s for s in human_data if s.get('language') == 'hi' and s['label'] == 'scam']

        logger.info(f"Translating from {len(en_samples)} English + {len(hi_samples)} Hindi samples")

        for sample in en_samples[:target_samples // 3]:
            telugu_text = translate_to_telugu(sample['text'], 'en')
            if validate_telugu_text(telugu_text):
                augmented.append({
                    'text': telugu_text,
                    'label': sample['label'],
                    'language': 'te',
                    'source': f"translated_from_en_{sample.get('source', 'unknown')}",
                    'category': sample.get('category', 'unknown'),
                    'augmented': True
                })

    if use_paraphrase:
        # Paraphrase existing Telugu samples
        for sample in valid_samples:
            if len(augmented) >= target_samples:
                break
            paraphrases = paraphrase_telugu(sample['text'])
            for para in paraphrases[:2]:  # Max 2 paraphrases per sample
                if para != sample['text'] and validate_telugu_text(para):
                    augmented.append({
                        'text': para,
                        'label': sample['label'],
                        'language': 'te',
                        'source': f"paraphrased_{sample.get('source', 'unknown')}",
                        'category': sample.get('category', 'unknown'),
                        'augmented': True
                    })

    # Trim to target
    augmented = augmented[:target_samples]

    # Save
    output_data = {
        'metadata': {
            'description': 'Augmented Telugu training data for Indian Scam Detector',
            'base_human_samples': len(valid_samples),
            'augmented_samples': len([s for s in augmented if s.get('augmented', False)]),
            'total_samples': len(augmented),
            'target_samples': target_samples,
            'categories': {k: len(v) for k, v in categories.items()},
            'no_synthetic_from_scratch': True,
        },
        'samples': augmented
    }

    output_file = Path(output_path)
    output_file.parent.mkdir(parents=True, exist_ok=True)

    with open(output_file, 'w', encoding='utf-8') as f:
        json.dump(output_data, f, indent=2, ensure_ascii=False)

    logger.info(f"Augmented data saved: {output_file}")
    logger.info(f"Total samples: {len(augmented)}")
    logger.info(f"Human base: {len(valid_samples)}")
    logger.info(f"Augmented: {len(augmented) - len(valid_samples)}")


def main():
    parser = argparse.ArgumentParser(description="Augment Telugu training data")
    parser.add_argument("--input", required=True, help="Input human-written data JSON")
    parser.add_argument("--output", required=True, help="Output augmented data JSON")
    parser.add_argument("--target", type=int, default=1000, help="Target number of samples")
    parser.add_argument("--translate", action="store_true", help="Use translation from EN/HI")
    parser.add_argument("--paraphrase", action="store_true", help="Use paraphrasing")

    args = parser.parse_args()

    augment_telugu_data(
        args.input,
        args.output,
        args.target,
        args.translate,
        args.paraphrase
    )


if __name__ == "__main__":
    main()