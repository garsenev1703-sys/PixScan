# PixScan для macOS

Сканируйте документы на Huawei PixLab, собирайте несколько листов в один PDF и отправляйте копии на печать. Бесплатное неофициальное приложение от [podped](https://boosty.to/podped). Интерфейс на русском и английском языках.

**[Скачать PixScan 2.2 для Mac](https://github.com/garsenev1703-sys/PixScan/releases/download/v2.2/PixScan-2.2.dmg)** · [Релизы](https://github.com/garsenev1703-sys/PixScan/releases) · [English](#english) · [Сообщить о проблеме](https://github.com/garsenev1703-sys/PixScan/issues)

## Совместимость

| Компонент | Что нужно |
| --- | --- |
| Mac | macOS 14 Sonoma или новее. Одна сборка Universal для Apple Silicon и Intel |
| Сканер | Huawei PixLab с совместимым драйвером сканера ICA для macOS |
| Копирование | Принтер, добавленный в системные настройки macOS |

На PixLab X1 по Wi-Fi проверены сканирование в версии 2.0 и обнаружение устройства с показанием тонера в 2.2. Тесты Intel выполнены через Rosetta на Apple Silicon. Другие модели, физический Intel Mac и чистая установка Sonoma пока не проверены.

## Установка

1. Найдите свою модель на [сайте поддержки Huawei](https://consumer.huawei.com/ru/support/) и установите драйвер сканера для macOS. Драйвер в комплект не входит. Убедитесь, что сканер виден в приложении «Захват изображений».
2. Скачайте DMG по ссылке выше, откройте его и перетащите PixScan в «Программы». Извлеките образ.
3. Откройте PixScan из «Программ». При работе по Wi-Fi разрешите доступ к локальной сети, если macOS его запросит.

Сборка имеет локальную подпись ad hoc без Developer ID и нотариального заверения Apple. Если macOS не удаётся проверить разработчика, сверьте контрольную сумму и следуйте [инструкции Apple](https://support.apple.com/ru-ru/102445) только при доверии к файлу. Не отключайте защиту системы.

Проверка DMG в Терминале для стандартной папки загрузок

```sh
shasum -a 256 ~/Downloads/PixScan-2.2.dmg
```

Ожидаемый SHA-256 — `4c67136b62daa1ed26b97ea977751b278590322e05931f40f596d32919afa1bb`.

## Первый документ

1. Положите лист на стекло и закройте крышку. Откройте «Сканирование».
2. Выберите цвет, разрешение и размер листа. Для начала подойдут A4 и 300 dpi.
3. Нажмите «Сканировать». Повторите для следующих листов. При необходимости поверните страницы и настройте яркость.
4. Отметьте нужные страницы и нажмите **⌘S**. Выберите место сохранения и проверьте готовый PDF перед выходом.

**Важно.** Когда флажок «Сохранять оригиналы» выключен, несохранённые страницы теряются при завершении подборки или выходе. После экспорта остаётся только PDF. Чтобы сохранять также исходные TIFF, включите флажок в настройках до сканирования.

Для бумажной копии выберите «Копирование», отсканируйте лист и укажите принтер и количество экземпляров в системном окне печати. Уровень тонера на главном экране ориентировочный и зависит от данных принтера.

## Если что-то не работает

- **Печать работает, сканера нет.** Проверьте драйвер ICA и «Захват изображений». Закройте другие программы сканирования, проверьте подключение к одной сети и нажмите «Повторить подключение».
- **Не виден тонер.** Проверьте очередь принтера в macOS. Показания расходников доступны не на всех устройствах.
- **Проблема повторяется.** В [Issues](https://github.com/garsenev1703-sys/PixScan/issues) укажите модель, версию macOS и PixScan, процессор, способ подключения, шаги и текст ошибки. Не прикладывайте личные документы, серийные номера или сетевые адреса.

## Сборка из исходников

На Mac с установленными инструментами разработчика Xcode и актуальным macOS SDK выполните в корне проекта

```sh
bash build.sh
bash package.sh
```

Первый скрипт собирает `PixScan.app` для arm64 и x86_64, второй создаёт `build/PixScan-2.2.dmg`. Контрольная сумма собственной сборки может отличаться.

Код подключения к сканеру находится в Device.swift, обработка страниц и экспорт PDF в Imaging.swift, хранение в Storage.swift, чтение состояния картриджа в Toner.swift. В Tools находятся генератор значка и тесты PDF, временных файлов, локализации, драйвера и однократного напоминания о поддержке.

## English

**[Download PixScan 2.2](https://github.com/garsenev1703-sys/PixScan/releases/download/v2.2/PixScan-2.2.dmg)** for macOS 14+ on Apple Silicon or Intel. This independent app scans documents, exports selected pages to PDF, prints copies and shows toner levels when available. Hardware testing is limited to the PixLab X1. Intel tests ran under Rosetta.

Install the Huawei ICA scanner driver for your model and check that Image Capture sees the scanner. Open the DMG, drag PixScan to Applications and launch it there. The app is ad hoc signed and has no Apple notarization. Verify the SHA-256 above and review [Apple’s guidance](https://support.apple.com/en-us/102445) if macOS cannot verify the developer.

Scan one sheet at a time, select pages and press **⌘S** to save a PDF before quitting. Enable original file retention before scanning to keep separate TIFF files. To build from source on macOS, run `bash build.sh` followed by `bash package.sh`.

---

PixScan — независимый проект podped, не связанный с Huawei. [Поддержать разработчика на Boosty](https://boosty.to/podped)
