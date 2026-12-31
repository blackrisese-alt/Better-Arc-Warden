# Better Arc Warden

Lua-скрипт для Arc Warden в Dota 2 с обновлениями через GitHub Releases. Требуется Umbrella с `NEW_UI_LIB`, `LIB_HEROES_DATA` и `CallbacksManager`.

## Установка и обновления

1. Скачайте `Arc_Warden.lua` из [последнего релиза](https://github.com/blackrisese-alt/Better-Arc-Warden/releases/latest) и поместите его в папку `Umbrella/scripts`. Если уже установлена предыдущая копия, переместите её из этой папки перед загрузкой новой.
2. Откройте **Heroes → Hero List → Better Arc Warden → Обновления**. Там видны установленная версия, результат проверки и описание релиза. Наведите курсор на «Что нового», чтобы прочитать изменения.
3. В главном меню Dota нажмите **Установить обновление**, затем **Перезагрузить скрипты**. Предыдущая версия сохраняется рядом с Lua-файлом как `Arc_Warden.lua.vX.Y.Z.bak`.

## Как выпустить новую версию

1. Обновите `ARC_VERSION` в начале `Arc_Warden.lua` и загрузите файл в корень ветки `main`.
2. В [GitHub Releases](https://github.com/blackrisese-alt/Better-Arc-Warden/releases/new) создайте релиз с таким же тегом, например `v1.6.2`. Тег должен указывать на коммит с обновлённым Lua-файлом. Приложите `Arc_Warden.lua` для первой установки.
3. После публикации обновите `release.txt` в ветке `main`. На первой строке укажите тег, на следующих — список изменений. Игра покажет этот текст и скачает Lua-файл из коммита с указанным тегом.

[Документация GitHub Releases](https://docs.github.com/en/repositories/releasing-projects-on-github/managing-releases-in-a-repository)

## Liquid Metal и SVG LED

- **Оформление HUD → Стиль интерфейса → Liquid Metal** включает хромированную панель двойника, рамки секций, ленту кастов и метки.
- **Радиусы способностей → SVG LED для поля и Спарков** накладывает движение оригинальных светящихся частиц на границы обеих способностей.

Кадры обоих эффектов встроены в Lua-файл. Исходники и лицензии. [Metal FX, MIT](https://github.com/Jakubantalik/metal-fx) · [SVG LED Shader, CC0](https://github.com/npanium/SVG-LED-Shader)
