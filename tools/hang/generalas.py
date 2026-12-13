import wave, sys
from piper import PiperVoice, SynthesisConfig
v = PiperVoice.load("./hu_HU-imre-medium.onnx", config_path="./hu_HU-imre-medium.onnx.json")
mondatok = ["Basszus!", "A francba!", "A kurva életbe!", "Az istenit neki!", "Hogy a fene egye meg!",
	"A rohadt életbe!", "Te jó ég, ez nem igaz!", "Hogy rohadna meg!"]
cfg = SynthesisConfig(length_scale=0.88, noise_scale=0.7, noise_w_scale=0.8)
for i, m in enumerate(mondatok):
    with wave.open(f"./k{i}.wav", "wb") as w:
        v.synthesize_wav(m, w, syn_config=cfg)
    print(i, m)
