# Звуки рабочего терминала

Файлы находятся в `res://assets/audio/dispatch/`. Формат WAV PCM, 48 кГц, 16 бит. У файлов с суффиксом `_loop` настроено зацикливание в Godot. Ветер и дыхание идут через Ambience, остальные события через Effects.

| Файл | Событие в игре |
| --- | --- |
| `phone_incoming_loop.wav` | Входящий звонок. Остановить на Answer, Decline или когда звонящий кладёт трубку. |
| `phone_pickup.wav`, `phone_hangup.wav` | Снятие трубки и завершение разговора. |
| `phone_dial_tone_loop.wav` | Линия готова к набору. Остановить при наборе номера. |
| `phone_dial_keys.wav` | Короткая последовательность тонов для Call Desk. |
| `phone_ringback_loop.wav` | Гудки исходящего звонка. Остановить, когда дежурный ответит. |
| `phone_busy_loop.wav` | Линия занята. Остановить при закрытии панели звонка. |
| `chat_incoming.wav` | Входящее сообщение в Dispatch, Crews или Police Line. |
| `report_confirmed.wav` | Система приняла назначение бригады или передачу вызова полиции. |
| `radio_squelch.wav` | Конец реплики по рации. |
| `typing_a.wav`, `typing_b.wav`, `typing_c.wav` | Физические нажатия при наборе. Чередовать варианты. Для Enter есть `../sfx/key_enter.wav`. |
| `crt_static_burst.wav` | Короткий всплеск шума при сбое монитора. |
| `crt_shutdown.wav` | Подтверждение Shut Down, в момент схлопывания изображения. |
| `operator_breath_a.wav`, `operator_breath_b.wav` | Редкий выдох героя в паузах между репликами. |
| `winter_wind_loop.wav` | Ветер за окном. Начальный уровень проигрывателя −7 dB поверх шины Ambience. |

Телефонную петлю и снятие трубки стоит воспроизводить разными проигрывателями. Для рабочего стола можно переиспользовать щелчки и фон из главного меню: `../sfx/mouse_click.wav`, `../sfx/relay_tick.wav`, `../sfx/server_hum.wav` и `../sfx/tape_hiss.wav`.

## Источники

Ассеты нарезаны из публичных превью Freesound. Все перечисленные записи опубликованы под [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

| Файлы | Источник |
| --- | --- |
| `phone_incoming_loop.wav` | Hockinfinger, [Stromberg Carlson 1543](https://freesound.org/people/Hockinfinger/sounds/274436/) |
| `phone_pickup.wav`, `phone_hangup.wav` | cookies+policy, [Rotary Phone Pick up and Hang up](https://freesound.org/people/cookies%2Bpolicy/sounds/556491/) |
| `phone_dial_tone_loop.wav`, `phone_ringback_loop.wav`, `phone_busy_loop.wav` | tt_runscript, [Dial tone](https://freesound.org/people/tt_runscript/sounds/337656/) · [Ringback](https://freesound.org/people/tt_runscript/sounds/337658/) · [Busy](https://freesound.org/people/tt_runscript/sounds/337657/) |
| `phone_dial_keys.wav` | Breviceps, [Phone Dial](https://freesound.org/people/Breviceps/sounds/466832/) |
| `chat_incoming.wav`, `report_confirmed.wav` | deadrobotmusic, [Notification Sound 1](https://freesound.org/people/deadrobotmusic/sounds/750607/) · [Notification Sound 2](https://freesound.org/people/deadrobotmusic/sounds/750608/) |
| `radio_squelch.wav` | JovianSounds, [Radio Sign Off / Squelch](https://freesound.org/people/JovianSounds/sounds/524205/) |
| `typing_a.wav`, `typing_b.wav`, `typing_c.wav` | mccreery, [Mechanical keyboard typing](https://freesound.org/people/mccreery/sounds/509171/) |
| `crt_static_burst.wav`, `crt_shutdown.wav` | TRP, [TV, CRT, turning on off, static, click](https://freesound.org/people/TRP/sounds/616850/) |
| `operator_breath_a.wav`, `operator_breath_b.wav` | giddster, [Breathing, calm, mouth exhale](https://freesound.org/people/giddster/sounds/336532/) |
| `winter_wind_loop.wav` | Tonmeister88, [Wind Howling, empty Church close to window](https://freesound.org/people/Tonmeister88/sounds/557380/) |
