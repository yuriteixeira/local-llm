# My experiments with inference engines, models & presets

## Disclaimer

This repo have no intention to be a generic solution. Instead, it hopes to serve as a base for you to fork, adapt and start experimenting.

Use AI to help you out!

## Workflow

Run these commands from the repo root. Replace `<engine>` with `llama-cpp` or `basalt`.

1. Pick a model that fits your hardware. Use `model-presets.llama-cpp.ini` for llama.cpp or `model-presets.basalt.json` for Basalt.
2. Run `./manage-server.sh download-models` for llama.cpp or `PRESET=model-presets.basalt.json ./manage-server.sh download-models` for Basalt.
3. On a fresh clone, run `git submodule update --init engines/<engine>/src`. Build with `./manage-server.sh update-build <engine>`, then run `./manage-server.sh install --engine <engine> --host 127.0.0.1`. This starts the service and enables it at boot. Check `curl -fsS http://127.0.0.1:8080/v1/models`. For Basalt, wait until `curl -fsS http://127.0.0.1:8080/health` reports `"loaded": true`. If the model does not load, run `./manage-server.sh logs`.
4. In Pi, use `/llama` for llama.cpp. For Basalt, copy [the example config](examples/pi/models.json) to `~/.pi/agent/models.json` if you do not have one. Otherwise, add its `basalt` entry to your existing `providers` object. Then select `/model basalt/qwen4` and send a prompt.
5. Prompt the hell out of it and start your tweaking journey!

## About the inference engines inside `./engines`

This project supports llama.cpp and Basalt. Basalt requires an NVIDIA Blackwell GPU.

### Updating the inference engines

To fetch the latest llama.cpp release and compile it, run:

```sh
./manage-server.sh changelog    # To see what's changed before you update (depends on Pi configured with a working model)
./manage-server.sh update-build # Point engine's submodule to the latest release and re-build it (pass a git ref for a branch or tag)
```
