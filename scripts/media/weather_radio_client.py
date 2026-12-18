"""QML adapter for the authenticated, restricted Weather Radio socket."""
import json
import sys

from dedicated_weather_radio_owner import WeatherRadioController, send_weather


def main():
    try:
        peer, op, raw = sys.argv[1:]
        if len(raw) > 8192 or op not in WeatherRadioController.fields:
            raise ValueError("Invalid request")
        response = send_weather(op, json.loads(raw), owner_peer=peer)
    except (OSError, ValueError, RuntimeError):
        response = {"version": 1, "ok": False, "error": {"code": "WEATHER_OWNER_UNAVAILABLE"}}
    print(json.dumps(response, separators=(",", ":")))
    return 0 if response.get("ok") else 1


if __name__ == "__main__":
    sys.exit(main())
