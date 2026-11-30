"""Kullanıcının kendi ses örneğinden (ref.wav) başka dillerde niyet sesi üretir.
Model: Chatterbox Multilingual (Resemble AI, MIT lisansı, ticari kullanım serbest).
Her cümle en fazla 3 kez üretilir; konuşma tanıma ile metne en yakın olan seçilir.
Kullanım: python gen_niyet.py <dil> <çıkış klasörü>
"""
import difflib, json, os, re, sys, unicodedata

import torch, torchaudio
from chatterbox.mtl_tts import ChatterboxMultilingualTTS
from faster_whisper import WhisperModel

lang, out = sys.argv[1], sys.argv[2]
here = os.path.dirname(os.path.abspath(__file__))
cfg = json.load(open(os.path.join(here, 'niyet_voice.json')))[lang]
os.makedirs(out, exist_ok=True)
torch.manual_seed(7)
tts = ChatterboxMultilingualTTS.from_pretrained(device='cpu')
asr = WhisperModel('small', device='cpu', compute_type='int8')
asr_lang = cfg.get('asr', cfg['model'])
# Puanlama için metin (seslendirilen yazımdan farklı olabilir).
check = cfg.get('check', cfg['texts'])

def norm(t):
    t = unicodedata.normalize('NFKD', t.lower())
    t = ''.join(c for c in t if not unicodedata.combining(c))
    return re.sub(r'[^\w]+', ' ', t).strip()

report = {}
for uid, text in cfg['texts'].items():
    best = (-1.0, None, '')
    for attempt in range(3):
        wav = tts.generate(text + '.', language_id=cfg['model'],
                           audio_prompt_path=os.path.join(here, 'ref.wav'),
                           exaggeration=0.45, cfg_weight=0.0, temperature=0.7)
        path = os.path.join(out, f'{uid}.try.wav')
        torchaudio.save(path, wav, tts.sr)
        segs, _ = asr.transcribe(path, language=asr_lang, beam_size=5)
        heard = ' '.join(s.text for s in segs)
        score = difflib.SequenceMatcher(None, norm(check[uid]), norm(heard)).ratio()
        if score > best[0]:
            best = (score, wav, heard)
        print(f'{lang} {uid} deneme {attempt + 1}: {score:.2f} | {heard}', flush=True)
        if score >= 0.85:
            break
    torchaudio.save(os.path.join(out, f'niyet_{uid}_{lang}.wav'), best[1], tts.sr)
    os.remove(os.path.join(out, f'{uid}.try.wav'))
    report[uid] = {'score': round(best[0], 3), 'heard': best[2]}
json.dump(report, open(os.path.join(out, f'rapor_{lang}.json'), 'w'), ensure_ascii=False, indent=1)
