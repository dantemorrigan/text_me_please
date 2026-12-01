# Звуки рабочего терминала

Файлы находятся в `res://assets/audio/dispatch/`. Формат WAV PCM, 48 кГц, 16 бит. У файлов с суффиксом `_loop` настроено зацикливание в Godot. Шум компьютера, гул лампы, ветер и дыхание идут через Ambience, остальные события через Effects.

| Файл | Событие в игре |
| --- | --- |
| `phone_incoming_loop.wav` | Входящий звонок. Остановить на Answer, Decline или когда звонящий кладёт трубку. |
| `phone_pickup.wav`, `phone_hangup.wav` | Снятие трубки и завершение разговора. |
| `../voices/<голос>_<s|m|l><1-3>.wav` | Быстрая болтовня на вымышленных слогах через телефонный фильтр. 9 голосов, у каждого персонажа свой (`CHARACTER_VOICES` в `desktop_audio.gd`). Длина фразы зависит от длины реплики. |
| `phone_dial_tone_loop.wav` | Линия готова к набору. Остановить при наборе номера. |
| `phone_dial_keys.wav` | Короткая последовательность тонов для Call Desk. |
| `phone_ringback_loop.wav` | Гудки исходящего звонка. Остановить, когда дежурный ответит. |
| `phone_busy_loop.wav` | Линия занята. Остановить при закрытии панели звонка. |
| `chat_incoming.wav` | Входящее сообщение в Dispatch, Crews или Police Line. |
| `report_confirmed.wav` | Система приняла назначение бригады или передачу вызова полиции. |
| `radio_squelch.wav` | Конец реплики по рации. |
| `typing_a.wav`, `typing_b.wav`, `typing_c.wav` | Физические нажатия при наборе. Чередовать варианты. Для Enter есть `../sfx/key_enter.wav`. |
| `crt_static_burst.wav` | Короткий всплеск шума при сбое монитора. |
| `computer_power_off.wav` | Выключение терминала и момент, когда Джонни удаляет переписку. |
| `crt_shutdown.wav` | Запасной щелчок выключения ЭЛТ. |
| `operator_breath_a.wav`, `operator_breath_b.wav` | Редкий выдох героя в паузах между репликами. |
| `winter_wind_loop.wav` | Дальний ветер за окном, −25 dB поверх шины Ambience. |
| `ceiling_light_loop.wav` | Гул потолочной лампы, −12 dB поверх шины Ambience. |
| `computer_running_loop.wav` | Постоянный шум работающего компьютера, −9 dB поверх шины Ambience. При перезагрузке затихает и возвращается вместе с рабочим столом. |
| `light_switch_on.wav` | Щелчок включения света для будущих сцен с электропитанием. |
| `drink_sip.wav`, `food_bite.wav` | Короткий глоток воды или кофе (0,69 с) и один укус еды (0,68 с). Звучат при использовании припаса. |
| `crt_start_soft.wav` | Короткий приглушённый щелчок ЭЛТ при первом включении. Подготовлен из `../sfx/crt_power_on.wav`. |
| `hard_drive_boot.wav` | Тихий звук жёсткого диска при первой загрузке и восстановлении. Высокие частоты приглушены. |
| `courier_knock_distant.wav` | Приглушённый стук с улицы, когда курьер приходит к наружной двери. |

Телефонная петля и снятие трубки воспроизводятся разными проигрывателями. При переходе с главного меню на рабочий стол включается отдельный фон помещения.

## Источники

Болтовня для телефонных реплик синтезирована для проекта скриптом `tools/voice_babble.py`. Записи из таблицы ниже нарезаны из публичных превью Freesound и опубликованы под [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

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

Опубликованные в проекте звуки лампы, выключателя, еды, питья, жёсткого диска, выключения компьютера и стука курьера подготовлены из записей, которые прислал автор проекта.

Петля `computer_running_loop.wav` смешана из присланной записи жёсткого диска и `../sfx/server_hum.wav`. [Источник комнатного тона](../SOURCES.md).
