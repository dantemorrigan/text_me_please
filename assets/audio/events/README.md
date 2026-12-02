# Звуки событий

Каждый тип события имеет свой тембр, чтобы игрок узнавал происходящее на слух. Все файлы синтезированы скриптом `tools/event_sfx.py` (`python3 tools/event_sfx.py`, нужны numpy и scipy), сторонних записей нет, лицензия не требуется.

| Событие | Звук | Где подключён |
| --- | --- | --- |
| Камера потеряла сигнал | `camera_lost_1..3` (три варианта: треск, падающий свист строчной развёртки, рваный снег, щелчок). Тише, если камера не на экране | `desktop_notices.notify_camera_faults` |
| Камера перезагружена | `camera_online` | `desktop_room.restart_camera` |
| Сообщение бригады | `crew_radio` (шипение рации, роджер-бип) | `desktop_audio.notice_sound` |
| Бригада назначена | `crew_dispatched` | `desktop_case_forms._assign` |
| Сообщение полиции | `police_notice` (телетайп и два тона) | `desktop_audio.notice_sound` |
| Рапорт полиции отправлен | `police_sent` (длинный телетайп, звонок каретки) | форма рапорта, звонок |
| Подозрительное у двери или в коридоре | `security_alert` (два низких зуммера) | `desktop_audio.notice_sound` |
| Генератор или линия перегружены | `power_warning` | `desktop_audio.notice_sound` |
| Замок перегревается | `lock_overheat` (реле и искрение) | `desktop_audio.notice_sound` |
| Дверь двигается | `door_bolt` (соленоид и засов) | `desktop_room.on_door_actuated` |
| Закончились еда, вода, силы | `supplies_low` (мягкая маримба вниз) | `desktop_audio.notice_sound` |
| Личное сообщение | `pager_beep` (пейджер) | `desktop_audio.notice_sound` |
| Заказ в магазине оформлен | `order_placed` (матричный принтер) | `desktop_dialogs._confirm_shop_order` |
| Курьер передал заказ | `parcel_received` (коробка на стол) | `desktop_notices.on_order_received` |
| Обычное сообщение диспетчера | `../dispatch/chat_incoming.wav` (как было) | — |
