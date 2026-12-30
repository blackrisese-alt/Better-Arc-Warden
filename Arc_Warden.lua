-- Better Arc Warden release
local ARC_VERSION = "v1.7.0"

-- ╭────────────  BETTER ARC WARDEN  ────────────╮
-- │         uczone.gitbook.io/api-v2.0/         │
-- │               t.me/Script1ngo               │
-- ╰─────────────────────────────────────────────╯

local UI,Data,R=NEW_UI_LIB,LIB_HEROES_DATA,LIB_RENDER
local HERO="npc_dota_hero_arc_warden"
local function report(message)
    if log then log("[Better Arc Warden 88] "..tostring(message)) elseif Log then Log.Write("[Better Arc Warden 88] "..tostring(message)) end
end
if not (UI and Data and CallbacksManager) then report("Missing NEW_UI_LIB, LIB_HEROES_DATA or CallbacksManager") return {} end
local E,N,A=Entity,NPC,Ability
local O,FOE,ALLY=Enum.UnitOrder,Enum.TeamType.TEAM_ENEMY,Enum.TeamType.TEAM_FRIEND
local Q,W,F,D="arc_warden_flux","arc_warden_magnetic_field","arc_warden_spark_wraith","arc_warden_tempest_double"
local PIKE,THORN="item_hurricane_pike","item_bloodthorn"
local SILENCE="modifier_bloodthorn_debuff"
local pos=E.GetAbsOrigin
local paths={}
local function texture(name)
    if paths[name] then return paths[name] end
    local path
    if name:sub(1,5)=="item_" then path="panorama/images/items/"..name:sub(6).."_png.vtex_c"
    else path="panorama/images/spellicons/"..name.."_png.vtex_c" end
    paths[name]=path
    return path
end
local function choices(names)
    local list={}
    for i,name in ipairs(names) do list[i]={name,texture(name),true} end
    return list
end

local SCRIPT_ID="better_arc_warden_uc"
local instance={manager=CallbacksManager,data=Data}
local previous=type(UI)=="table" and UI.__betterArcWarden
if type(previous)=="table" and previous.manager==CallbacksManager and previous.data==Data then return {} end

local m={}
local page,root=UI.create_tab(true,"Better Arc Warden",3,HERO)
local comboPage=root:create("Комбо")
local spellsPage=root:create("Способности")
local doublePage=root:create("Двойник")
local pushPage=root:create("Пуш")
local visualPage=root:create("HUD")
local effectsPage=root:create("Стекло и эффекты")
local zonesPage=root:create("Зоны и руны")

function m.readNumber(setting,lo,hi,default)
    local n=setting()
    if type(n)~="number" or n~=n then return default end
    if n<lo then return lo end
    if n>hi then return hi end
    return n
end
local controls=page:create("Клавиши и включение")
m.on=controls:switch("Включить",false,texture(D),"Сборка 87. Автоматизация игры может привести к блокировке аккаунта.")
local function section(parent,name)
    return parent:create(name):link_to_ui_disable_condition(m.on)
end
m.main=controls:bind("Общее комбо",nil,""):link_to_ui_disable_condition(m.on)
m.clone=controls:bind("Только двойник",nil,""):link_to_ui_disable_condition(m.on)
m.auto=controls:bind("Автопуш • вкл / выкл",nil,""):link_to_ui_disable_condition(m.on)
m.rally=controls:bind("К герою",nil,"","Удерживайте для сбора двойника и его свободных иллюзий. Отпустите для возврата к прежнему режиму. Приказ мышью отменяет сбор до следующего нажатия."):link_to_ui_disable_condition(m.on)
m.save=controls:bind("Помощь герою",nil,""):link_to_ui_disable_condition(m.on)
m.exclusive=controls:switch("Клавиши только для комбо",true,"",
    "Нажатия клавиш комбо не передаются в игру."):link_to_ui_disable_condition(m.on)
local speedUI=section(page,"Темп игры")
m.tempo=speedUI:combo("Профиль",{"Rage","Обычный"},1,texture(THORN),"Rage: без дополнительной паузы после подтверждённого каста, ускоренный повтор приказов и параллельная работа героев. Обычный: настраиваемая пауза после каста.")
m.sequence=speedUI:switch("Ульта → контроль → поле → Flux → Спарк",true,texture(Q),"Призыв двойника, доступный контроль, подходящий Magnetic Field, Flux, Spark и атака. КД и недоступные действия пропускаются. Сейв и снятие Linken’s важнее.")
m.normalPace=speedUI:slider("Пауза обычного комбо",0,160,0,"%d мс",texture(Q),"Минимальный интервал после подтверждённого каста. Не влияет на Rage или защитные действия."):visible_condition(function() return m.readNumber(m.tempo,1,2,1)==2 end)
m.instant=speedUI:switch("Продолжать после предмета",true,texture("item_sheepstick"),"Rage продолжает серию только после подтверждения мгновенного действия игрой."):visible_condition(function() return m.readNumber(m.tempo,1,2,1)==1 end)
m.rageOrders=speedUI:slider("Лимит подтверждённых действий",2,4,3,"%d",texture(THORN),"До 3 действий за обновление на героя по умолчанию. Следующий приказ только после свежего подтверждения, без отмены каст-поинта."):visible_condition(function() return m.readNumber(m.tempo,1,2,1)==1 and m.instant() end)
m.parallel=speedUI:switch("Flux и Спарк вместе",true,texture(F),"В Adaptive Combo второй герой ставит разрешённый Спарк, пока первый применяет Flux. Если Спарк недоступен, сохраняется порядок способностей."):visible_condition(function() return m.readNumber(m.tempo,1,2,1)==1 end)
m.pushTempo=speedUI:switch("Быстрый автопуш",true,texture(D),"Раньше обновлять ближайшую волну, быстрее менять маршрут и выходить из леса."):visible_condition(function() return m.readNumber(m.tempo,1,2,1)==1 end)
m.advanced=controls:switch("Расширенные настройки",false,"","Показывает тонкие настройки боя, маршрута и HUD. Скрытые параметры сохраняют свои значения.")
local targeting=section(comboPage,"1 • Выбор цели")
m.selection=targeting:combo("Цель комбо",{"Свободная","Минимум HP","В радиусе курсора","По ситуации","Захват","Фиксированный фокус"},1,"",
    "Захват переключает врагов повторным нажатием. Фиксированный фокус держит одного врага до отпускания клавиши. Приоритет у цели под курсором."):link_to_ui_disable_condition(m.on)
local focusUI=section(comboPage,"2 • Приоритет цели")
m.priorityMode=focusUI:combo("Приоритет в режиме «По ситуации»",{"Баланс","Меньше ударов до убийства","В радиусе обоих","Ближе к курсору"},1,"","Влияет на автоматический выбор. Ручной захват сохраняется."):visible_condition(function() return m.readNumber(m.selection,1,6,1)==4 end)
m.comboRange=targeting:slider("Дальность поиска",2100,24000,8000,nil,"","Дальность поиска при нажатии комбо. В режимах с курсором врага под мышью можно выбрать и за пределами этой дальности."):visible_condition(function()
    return m.readNumber(m.selection,1,6,1)~=3
end):link_to_ui_disable_condition(m.on)
m.cursorRadius=targeting:slider("Радиус курсора",100,1200,350,nil,""):visible_condition(function()
    return m.readNumber(m.selection,1,6,1)==3 or m.readNumber(m.selection,1,6,1)==5 or m.readNumber(m.selection,1,6,1)==6
end):link_to_ui_disable_condition(m.on)
m.unlock=targeting:bind("Сброс захвата",nil,"","Снять фокус. Ручной приказ герою также отключает его комбо."):visible_condition(function()
    return m.readNumber(m.selection,1,6,1)==5 or m.readNumber(m.selection,1,6,1)==6
end):link_to_ui_disable_condition(m.on)
m.lockPick=targeting:combo("Выбор при захвате",{"Курсор и цикл","Только курсор","Ближайший по очереди"},1,"",
    "При новом нажатии явное наведение на другого героя важнее списка ранее выбранных целей."):visible_condition(function()
    local mode=m.readNumber(m.selection,1,6,1)
    return mode==5 or mode==6
end)
m.lockFog=targeting:slider("Удержание захвата в тумане",0,5,3,"%d с","","0 — снять захват при потере видимости. Без обзора используются только последние известные координаты."):visible_condition(function()
    local mode=m.readNumber(m.selection,1,6,1)
    return mode==5 or mode==6
end)
m.lockNext=targeting:switch("Следующая цель после гибели",false,"","В режиме захвата продолжить бой с ближайшей доступной целью после гибели текущей. Не снимает захват при временной неуязвимости."):visible_condition(function()
    local mode=m.readNumber(m.selection,1,6,1)
    return mode==5 or mode==6
end)
m.help=targeting:switch("Подключать двойника",true,texture(D),"Общее комбо управляет обоими героями.")
m.towerDive=targeting:switch("Дайв под башни в комбо",true,texture(D),
    "При удержании комбо или захвате разрешает герою и двойнику преследовать выбранного врага под башней, включая Blink, Pike и шаг в купол. На автопуш, сопровождение и сейв не влияет. Фонтан по-прежнему запрещён.")
m.blade=targeting:switch("Бить в Blade Mail",false,texture("item_blade_mail"),
    "Продолжать бой, пока противник отражает урон."):link_to_ui_disable_condition(m.on)
local function profile(parent,title)
    local group=section(parent,title)
    local p={}
    p.spells=group:multiselectable("Способности",choices({Q,F,W}),true,"","Выберите доступные способности. Чтобы менять порядок вручную, отключите «Ульта → контроль → поле → Flux → Спарк» в разделе «Темп игры».")
    p.pike=group:combo("Hurricane Pike",{"Вручную","Только спасение","Спасение и комбо"},3,texture(PIKE),
        "Отдельная настройка. В комбо отталкивает близкого врага и продолжает атаку. При угрозе проверяет место приземления.")
    p.chase=group:switch("Догонять с Pike",true,texture(PIKE),
        "В режиме «Спасение и комбо» толкнуть себя к дальней цели, если это выводит на дистанцию атаки."):visible_condition(function() return p.pike()==3 end)
    p.blink=group:switch("Blink в комбо",true,texture("item_blink"),
        "Прыгать на видимую точку в радиусе атаки. Приоритет у действующего купола и позиции для перекрытия. Учитывает улучшенные Blink.")
    p.manta=group:combo("Manta в бою",{"Авто","Только развеивание","По списку предметов","Выключено"},1,texture("item_manta"),
        "Авто применяет Manta для развеивания или при сближении с целью. Первые два режима работают независимо от списка предметов. Только развеивание и Выключено также запрещают расход на пуше.")
    p.bkb=group:slider("BKB при числе врагов",0,5,2,nil,texture("item_black_king_bar"))
    p.items=UI.get_default_items(parent,m.on)
    return p
end
UI.add_item_to_list("linkbreaker_items",6,{Q,texture(Q),true})
m.hero=profile(page,"Бой • Герой")
m.double=profile(doublePage,"Бой • Двойник")
local behavior=section(doublePage,"Поведение")
m.spawn=behavior:switch("Автопризыв",true,texture(D),"Призывать двойника для комбо и автопуша.")
m.idle=behavior:combo("Без команды",{"Сопровождать героя","Автопуш","Вручную"},1,"",
    "Что делать двойнику, когда вы не нажимаете клавиши."):link_to_ui_disable_condition(m.on)
m.returnEscort=behavior:switch("Возврат к герою",true,texture(D),
    "После последнего ручного приказа двойнику включить сопровождение. Новый приказ запускает отсчёт заново.")
m.returnDelay=m.returnEscort:slider("Время возврата",1,10,5,"%d с","","Отсчёт идёт от последней команды двойнику. Приказ только герою не сбрасывает таймер."):visible_condition(function()
    return m.returnEscort()
end)
m.guard=behavior:switch("Автокомбо при сопровождении",true,texture(D),
    "Атаковать врага рядом с героем. Радиус можно изменить в шестерёнке."):visible_condition(function()
    return m.readNumber(m.idle,1,3,1)==1 or m.returnEscort()
end):link_to_ui_disable_condition(m.on)
m.guardRadius=m.guard:slider("Радиус вокруг героя",300,1600,900,"%d","")
m.escortFarm=behavior:switch("Лес при сопровождении",true,"",
    "Фармить ближайшие лагеря, пока рядом нет противников."):visible_condition(function()
    return m.readNumber(m.idle,1,3,1)==1 or m.returnEscort()
end):link_to_ui_disable_condition(m.on)
m.escortRadius=m.escortFarm:slider("Радиус фарма от героя",400,1700,1200,"%d","")
local reaction=section(doublePage,"После смерти героя")
m.afterDeath=reaction:combo("После смерти героя",{"Продолжить бой и пушить","Автопуш","Как обычно"},1,texture("item_sheepstick"),
    "После гибели героя общая клавиша комбо управляет двойником.")
m.keepBattle=reaction:switch("Закончить бой после возрождения",true,texture(THORN),"До трёх секунд удерживать текущую цель рядом с двойником после возрождения героя. Только при продолжении боя после смерти."):visible_condition(function() return m.readNumber(m.afterDeath,1,3,1)==1 end)
reaction=section(doublePage,"Ответная атака и движение")
m.kite=reaction:switch("Шаг после выстрела",true,"","После выстрела держать дистанцию или догонять цель.")
m.retaliate=reaction:switch("Ответ на атаку",true,texture(Q),"Отвечать нападающему при сопровождении, пуше и в свободном режиме. Комбо, спасение и ручной приказ важнее.")
m.weakAttacker=m.retaliate:switch("Приоритет добивания на пуше",true,texture(THORN),"Из нападающих выбирать того, кого быстрее убить с учётом здоровья, брони и расстояния.")
m.retaliateRange=m.retaliate:slider("Дальность ответа",500,1650,1200,nil,"")
local aid=section(doublePage,"Спасение героя")
m.withdraw=aid:switch("Отход к фонтану",true,texture(PIKE),
    "Удерживайте помощь. Двойник толкает героя к базе первым. Герой ждёт конца толчка и использует свою Pike.")
m.saveBlink=m.withdraw:switch("Blink для спасения",true,texture("item_blink"),
    "Если Pike не достаёт до героя, двойник прыгнет в видимую безопасную точку рядом с ним. Работает при удержании помощи.")
m.resumePush=m.withdraw:switch("Пуш после спасения",true,texture(D),
    "После спасения двойник продолжит бой или пойдёт пушить. Если выключить, вернётся к прежней задаче.")
m.support=aid:multiselectable("Защита героя",choices({"item_sphere","item_solar_crest","item_glimmer_cape","item_pavise","item_mjollnir"}),true,"",
    "Выберите предметы для помощи герою. Перетащите иконки, чтобы изменить порядок.")
m.emergency=aid:switch("Экстренная помощь",true,texture("item_glimmer_cape"),"Спасать героя при низком здоровье и атаке вблизи.")
m.gift=aid:switch("Щит перед исчезновением",true,texture("item_mjollnir"),
    "Перед исчезновением передать герою щит из списка защиты.")
local tactics=section(comboPage,"3 • Совместная атака")
m.adaptive=tactics:switch("Adaptive Combo",true,texture(THORN),
    "Герой и двойник учитывают видимые предметы и защиту цели. При выключении действует обычное комбо.")
m.sustained=focusUI:switch("Стабильный фокус",true,texture(Q),"В режиме «По ситуации» не менять цель из-за малой разницы в дистанции. Добивание и прерывание важнее.")
m.sustained:visible_condition(function() return m.readNumber(m.selection,1,6,1)==4 end)
m.focusTime=focusUI:slider("Удержание цели",0,1500,620,"%d мс","","При близких оценках сохранять текущую цель. Учитывается со стабильным фокусом."):visible_condition(function() return m.readNumber(m.selection,1,6,1)==4 and m.sustained() end)
m.pairShot=m.adaptive:switch("Парное добивание",true,texture(D),"Если двух ближайших выстрелов хватает для убийства, сохранить предметы и атаковать вместе.")
m.followShot=m.pairShot:switch("Дострел напарника",true,texture(D),"Если атака напарника уже летит и не добивает цель, второй герой завершит залп обычной атакой. Не мешает прерыванию каста."):visible_condition(function() return m.adaptive() and m.pairShot() end)
m.passCombo=m.adaptive:switch("Передать комбо двойнику",true,texture(D),"Если во время общего комбо вы вручную двигаете только героя, двойник продолжит бить прежнюю цель до отпускания клавиши. Захват и фиксированный фокус отменяются как обычно.")
m.predictMove=tactics:switch("Перехват с Blink и Pike",true,texture(PIKE),
    "Считать точку сближения по движению врага. Для Pike сначала повернуться. Если враг сам подходит, сохранить предмет.")
m.predictModel=tactics:combo("Расчёт движения",{"Адаптивный","Линейный","Осторожный"},1,texture(F),
    "Адаптивный: скорость и ускорение по нескольким наблюдениям; Линейный: последнее направление; Осторожный: меньше упреждение при разворотах и неизвестной траектории.")
m.smartETA=tactics:switch("Время перехвата цели",true,texture(Q),"Оценивает время выхода на дистанцию атаки с учётом скорости и направления цели, контроля и уже летящих атак. Влияет на приоритет по ситуации и оценку боя на пуше.")
local controlMenu=section(comboPage,"4 • Контроль и предметы")
m.quick=controlMenu:switch("Быстрые предметы",true,texture("item_sheepstick"),
    "Применять Hex и Abyssal в начале боя.")
m.burst=controlMenu:switch("Hex и Bloodthorn сразу",true,texture(THORN),
    "Дать оба эффекта сразу. Повторный Bloodthorn дождётся окончания первого.")
m.chain=controlMenu:switch("Контроль по очереди",true,texture("item_sheepstick"),
    "Согласовывать контроль героя, двойника и союзников. Если длительность неизвестна, дождаться снятия оглушения. Двойной Hex запрещён всегда.")
m.chainOverlap=m.chain:slider("Запас на стыке контроля",0,100,15,"%d мс",texture("item_sheepstick"),
    "Допустимое перекрытие при предсказанном попадании. Учитывается каст, разворот и задержка сети."):visible_condition(function() return m.chain() end)
controlMenu=section(comboPage,"5 • Защита цели и добивание")
m.link=controlMenu:switch("Сбивать Linken’s через Flux",true,texture(Q),
    "Добавьте Flux в способности и в список сбивания Linken’s.")
m.linkFallback=m.link:switch("Умное снятие Linken’s",true,texture("item_rod_of_atos"),
    "Герой и двойник выбирают способ снятия Linken’s по времени попадания и ценности предмета. При близком времени предпочтение у Flux. Atos, Diffusal, Disperser, Orchid и Nullifier должны быть разрешены в обоих списках. Hex и Bloodthorn сохраняются.")
m.ethereal=controlMenu:switch("Ethereal перед Дагоном",true,texture("item_ethereal_blade"),
    "Сначала ослабить цель с помощью Ethereal Blade, затем применить Dagon.")
m.finish=controlMenu:switch("Добивать Дагоном",true,texture("item_dagon_5"),"В бою сначала проверить смертельный магический урон.")
local adaptiveMenu=section(comboPage,"6 • Адаптивный контроль")
m.tpHex=adaptiveMenu:switch("Сбивать телепорт",true,texture("item_sheepstick"),"В бою прервать ТП текущей цели доступным Hex, даже если на ней уже есть безмолвие или корни. Учитывает время поворота и защиты."):link_to_ui_disable_condition(m.adaptive)
m.sideControl=adaptiveMenu:switch("Сбить второй каст",true,texture("item_sheepstick"),"В общем комбо двойник может прервать другого врага Хексом, пока основная цель под контролем. Захват и режимы с курсором это запрещают."):link_to_ui_disable_condition(m.adaptive)
m.crossControl=adaptiveMenu:switch("Перекрёстный контроль",true,texture("item_sheepstick"),
    "Когда текущая цель уже надёжно обездвижена, двойник может дать Hex или Abyssal другому врагу, который атакует вас или применяет канал. Фокус атаки не меняется. В режимах фиксированной цели, захвата и курсора выключено. Учитывает настройки предметов и защиту цели."):link_to_ui_disable_condition(m.adaptive)
m.probe=adaptiveMenu:switch("Выманивать развеивание",true,texture(Q),
    "Если у врага готова Manta или Satanic, а Hex недоступен, сначала дать Flux. Не задерживает прерывание каста."):link_to_ui_disable_condition(m.adaptive)
m.reapply=adaptiveMenu:switch("Вернуть контроль",true,texture("item_sheepstick"),
    "После снятия Bloodthorn сразу проверить Hex и повторное безмолвие. Вторая копия предмета не продлевает первую."):link_to_ui_disable_condition(m.adaptive)
local fieldMenu=section(spellsPage,"Magnetic Field")
m.fieldMode=fieldMenu:combo("Magnetic Field",{"Авто","По очереди","С перекрытием"},1,texture(W),
    "Авто закрывает обоих. По очереди продлевает защиту. С перекрытием ставит два купола на основного героя.")
m.coverInset=fieldMenu:slider("Запас внутри купола",3,70,26,"%d ед.",texture(W),"При перекрытии оставляет место для шага героя внутри обоих полей."):visible_condition(function() return m.readNumber(m.fieldMode,1,3,1)==3 end)
m.fieldLead=fieldMenu:switch("Купол в погоне",true,texture(W),
    "Смещать поле вперёд по пути атаки. Если враг прыгает или выходит из досягаемости до выстрела, сохранить купол до сближения.")
m.fastField=fieldMenu:switch("Ранний купол",true,texture(W),
    "Ставить поле сразу после быстрого контроля, до Spark и предметов на урон. Не прерывать начатый выстрел. При выключении сохраняется порядок способностей.")
m.aidField=m.fastField:switch("Купол от двойника",true,texture(W),
    "В общем комбо двойник может поставить поле вперёд на пути героя, если сам отстал, а герой уже атакует или занят прокастом.")
m.fieldPosition=fieldMenu:switch("Приоритет позиции в куполе",true,texture(W),
    "Герой и двойник занимают ближайшее действующее поле, если цель остаётся в зоне атаки. Далёкие поля и препятствия игнорируются.")
m.fieldStep=fieldMenu:slider("Максимальный шаг к куполу",60,420,190,"%d ед.",texture(W),
    "Ограничение полного пути до полезной точки внутри поля. При превышении комбо продолжается без отхода."):visible_condition(function() return m.fieldPosition() end)
m.recenter=fieldMenu:switch("Вернуться под купола",true,texture(W),
    "В общем комбо поправить позицию героя при небольшом выходе из перекрытия. Только пока цель остаётся в радиусе атаки."):visible_condition(function() return m.readNumber(m.fieldMode,1,3,1)==3 end)
local sparkMenu=section(spellsPage,"Spark Wraith")
m.reserveSpark=sparkMenu:switch("Сберечь второй Спарк",false,texture(F),"При совместной атаке дождаться активации уже поставленного Спарка, если цель остаётся в его центре. Не задерживает Спарк под конец защиты.")
m.reserveWindow=m.reserveSpark:slider("Ожидание активации",100,1500,650,"%d мс",texture(F))
m.reachSpark=sparkMenu:switch("Перехват на краю дальности",false,texture(F),"При погоне использовать край дальности, если прогнозируемая позиция останется внутри 75% радиуса Спарка.")
m.sparkLead=sparkMenu:slider("Упреждение Spark Wraith",0,100,65,"%d%%",texture(F))
m.sparkCoverage=sparkMenu:switch("Учитывать разброс прогноза",true,texture(F),"Подбирает внутри дальности применения точку, покрывающую наиболее вероятные положения бегущей цели. При контроле используется точка цели.")
m.returnSpark=sparkMenu:switch("Встречать после изгнания",true,texture(F),"Держать выбранную цель во время Eul, Astral или Disruption. Поставить Спарк к выходу, если видны цель и таймер."):link_to_ui_disable_condition(m.adaptive)
m.exitSpread=m.returnSpark:switch("Перекрыть выход",true,texture(F),"После Eul, Astral и Disruption один Спарк в центре, второй немного дальше по пути отхода. Обе зоны накрывают точку возвращения."):visible_condition(function() return m.returnSpark() end):link_to_ui_disable_condition(m.adaptive)
m.spread=sparkMenu:switch("Развести Спарки",true,texture(F),"Двумя Спарками накрывать текущий путь и выход из зоны. При контроле разрешить обе в одну точку."):link_to_ui_disable_condition(m.adaptive)
m.timedSpark=sparkMenu:switch("Спарк под конец BKB",true,texture(F),"Заранее поставить Spark Wraith, если известно время окончания защиты. Сопоставляет задержку активации и время BKB.")
m.fogSpark=sparkMenu:switch("Спарк в туман",false,texture(F),"Удерживайте комбо. Если бегущая цель пропала, один из двух героев поставит Spark по последнему курсу. Не расходует запас маны и не дублирует ловушку."):link_to_ui_disable_condition(m.adaptive)
local imageMenu=section(spellsPage,"Иллюзии")
m.images=imageMenu:switch("Иллюзии Manta",true,texture("item_manta"),
    "Иллюзии атакуют вместе с героем или помогают пушить.")
m.split=m.images:switch("Свободные иллюзии",true,texture("item_manta"),"Когда нет боевой цели, отправлять иллюзии на ближайшую волну или в лес. При ручном управлении не вмешиваться.")
m.siegeSplit=m.images:switch("Разделить осаду",true,texture("item_manta"),"Одна иллюзия помогает с постройкой, вторая забирает волну рядом. При малом здоровье здания обе его добивают.")
m.interceptImage=m.images:switch("Заход с двух сторон",true,texture("item_manta"),"Иллюзии расходятся при погоне и сразу бьют на дистанции атаки.")
m.continueImages=m.images:switch("Продолжить пуш",true,texture(D),"Оставить иллюзии на линии после дальнего ТП или исчезновения двойника. Требует «Свободные иллюзии».")
local route=section(pushPage,"Маршрут")
m.lane=route:combo("Куда идти",{"Прямой пуш","Свободная линия","Защита базы"},1,"","Без ожидания крипов. Защита базы выбирает вражескую волну ближе к своему фонтану.")
m.pin=route:bind("Закрепить линию",nil,"","Во время автопуша нажмите над нужной линией. Повторное нажатие над той же линией отменит выбор. Действует до конца жизни двойника.")
m.blinkPush=route:switch("Blink на пуше",true,texture("item_blink"),
    "Ускоряет выход к волне и движение по линии. Не прыгает под вышку или к видимым врагам.")
m.forest=route:switch("Лес по пути",true,"","Фармить лагеря по пути. Ближайшая волна важнее.")
m.waveRisk=route:switch("Прогноз риска волны",true,texture(F),"Не бежать к далёкой волне, если видимый вражеский герой успевает перехватить двойника. Не ограничивает ручное комбо и добивания в радиусе атаки.")
m.waveBudget=route:switch("Приоритет тайминга волны",true,texture(F),"Учитывать время подхода к видимой волне и остаток жизни двойника перед отклонением в лес или автоматическим телепортом.")
m.extra=m.forest:slider("Дополнительный путь",150,1800,950,nil,"")
local teleport=section(pushPage,"Телепортация")
m.travel=teleport:switch("Переброска с Travel",true,texture("item_travel_boots"),"Выберите линию и точку высадки. Без Travel можно использовать свиток двойника на союзную башню.")
m.tpMode=teleport:combo("Куда телепортироваться",{"Авто","По курсору","Верхняя линия","Центральная линия","Нижняя линия","Свободная линия"},1,texture("item_tpscroll"),
    "Выберите линию или укажите точку курсором. На свободной линии учитываются волны и видимые враги."):link_to_ui_disable_condition(m.travel):visible_condition(function() return m.travel() end)
m.landing=teleport:combo("Цель высадки",{"Дальше по линии","Ближе к волне","Сначала башня"},1,texture("item_travel_boots"),
    "Куда лететь на выбранной линии. Если цель недоступна, двойник проверит следующую."):visible_condition(function() return m.travel() and m.readNumber(m.tpMode,1,6,1)>=3 end):link_to_ui_disable_condition(m.travel)
m.tpRadius=teleport:slider("Радиус поиска у курсора",250,2500,1000,"%d",""):visible_condition(function() return m.travel() and m.readNumber(m.tpMode,1,6,1)==2 end):link_to_ui_disable_condition(m.travel)
local transfer=section(pushPage,"Подключение к бою")
m.joinTP=transfer:switch("ТП к комбо",false,texture("item_tpscroll"),"Только по клавише комбо или захвату. Двойник полетит к союзной башне, а с Travel ещё и к крипу. Нужны выигрыш во времени и достаточно жизни после ТП."):link_to_ui_disable_condition(m.travel)
m.tpGain=m.joinTP:slider("Минимальный выигрыш",1,7,2,"%d с","")
m.rallyTP=transfer:switch("ТП к герою",false,texture(D),"По клавише «К герою» разрешить ТП на безопасную союзную башню, если так быстрее. Соблюдает настройку свитка и запас маны."):link_to_ui_disable_condition(m.travel)
m.radar=m.travel:switch("Радар высадки",true,texture("item_tpscroll"),"Пропускать точки, к которым за время ТП успеет подойти видимый враг. При перелёте в комбо выбранная цель не считается подкреплением.")
m.relief=m.travel:switch("Защита своей базы",true,texture("item_tpscroll"),"При выборе ТП «Авто» перебросить двойника к своей башне у базы, если её атакует волна. Не прерывает бой с героем и осаду. В режиме «Свободная линия» отключено.")
m.scroll=m.travel:switch("Свиток без Travel",true,texture("item_tpscroll"),"Если у двойника готов обычный свиток, лететь только к союзным башням. Выбор линии и курсор сохраняются.")
local pushCombat=section(pushPage,"Бой на линии")
m.fight=pushCombat:switch("Драться один на один",true,"","Герой важнее крипов. У волны искать врага до 1650 ед. Если не удаётся сблизиться, вернуться к пушу.")
m.group=pushCombat:switch("Бой против двоих",true,texture(THORN),"На пуше драться против двух и более врагов с учётом их брони, урона, дистанции, контроля и помощи основного героя. Учитывает приближение видимых подкреплений. Ручное комбо важнее.")
m.reserve=pushCombat:slider("Запас маны для боя",0,450,100,nil,"")
m.flexMana=pushCombat:switch("Мана на перехват",true,texture(Q),"При близком враге оставить ману на Flux и контроль. Для быстрого прокаста учитывает сумму расхода Hex и Bloodthorn. Указанный вручную запас остаётся нижней границей.")
local farm=section(pushPage,"Фарм и волны")
m.clear=farm:multiselectable("Фарм и осада",choices({F,W,"item_hand_of_midas","item_manta","item_demonicon","item_shivas_guard","item_mjollnir"}),true,"","Выберите предметы и способности для пуша. Mjollnir даёт щит союзному крипу после гибели героя или перед исчезновением двойника.")
m.waveManta=farm:switch("Manta на волну",true,texture("item_manta"),
    "Создать иллюзии перед зачисткой, если нет героев рядом и хватает маны. Добивание важнее."):visible_condition(function() return m.clear("item_manta") and m.double.manta()~=2 and m.double.manta()~=4 end)
m.waveSize=m.waveManta:slider("Крипов для Manta",2,6,3,"%d",texture("item_manta"))
m.shots=farm:switch("Учитывать летящие атаки",true,"","Учитывать летящий урон по волне и строениям. Сохранять Manta, если цель уже добивают, и выбирать следующую цель.")
local siegeMenu=section(pushPage,"Осада")
m.siege=siegeMenu:switch("Ломать строения",true,"","Бить открытый трон с дистанции. При укреплении или бэкдоре держать позицию и бить доступных крипов.")
m.finishTower=m.siege:switch("Добить строение",true,"","При приоритете «Баланс» закончить осаду, если достаточно одного удара по зданию. Бой с героем важнее.")
m.convert=m.siege:switch("Осада после убийства",true,"","После гибели выбранного противника использовать короткое окно для осады ближайшего открытого здания. Угроза, ручное комбо, указанный лейн и приоритет волны важнее.")
m.priority=m.siege:combo("Приоритет пуша",{"Баланс","Сначала строения","Сначала волна"},1,"","В балансе сначала добить крипа одним ударом, затем бить здание.")
m.siegeManta=siegeMenu:switch("Manta на осаду",true,texture("item_manta"),"Использовать против доступных зданий. Учитывает запас маны, приближение врагов и время жизни."):visible_condition(function() return m.clear("item_manta") and m.double.manta()~=2 and m.double.manta()~=4 end)
m.guardCreep=siegeMenu:switch("Щит под башней",false,texture("item_mjollnir"),"При осаде применить выбранный в фарме Mjollnir на союзного крипа, которого бьёт башня. Не тратить на добиваемого крипа или почти разрушенную башню.")
local visualGroups={}
do
    local function groups(parent,names)
        for _,name in ipairs(names) do visualGroups[name]=section(parent,name) end
    end
    groups(visualPage,{"Панель двойника","Статус и диагностика","Оформление HUD","Шрифты и текст","Анимация текста"})
    groups(effectsPage,{"Стекло, блюр и тени","Анимации и переливы","Анимация полос"})
    groups(zonesPage,{"Спарки","Magnetic Field и руны","Радиусы способностей","Метки и время"})

end
local view=visualGroups["Панель двойника"]
m.bar=view:switch("Панель двойника",true,texture(D),"Зажмите ЛКМ на верхней строке панели и перетащите её. Положение сохранится после отпускания кнопки.")
m.preview=view:switch("Показывать до призыва",true,texture(D),"До появления двойника показывает готовность ульта и предметы героя. При пустом инвентаре видны способности."):link_to_ui_disable_condition(m.bar)
m.compare=view:combo("Второй ряд",{"Выключен","При наведении","В бою","Всегда"},2,texture(D),"Под предметами двойника показать готовность таких же предметов героя. При показе способностей сравниваются Q, W и E."):link_to_ui_disable_condition(m.bar)
m.spellPanel=view:switch("Способности вместо предметов",false,texture(W),"Всегда показывать четыре способности. При выключенной настройке до двух предметов видны рядом со способностями, от трёх — только заполненные слоты."):link_to_ui_disable_condition(m.bar)
m.timeline=view:switch("Шкала контроля",true,texture(THORN),"Когда Hex и Bloodthorn действуют одновременно, у каждого своя иконка, шкала и таймер. Последние полсекунды подсвечены золотым."):link_to_ui_disable_condition(m.bar)
m.statusStrip=view:switch("Контроль цели",true,texture(THORN),"Показывать оставшееся время Hex или Bloodthorn рядом с именем видимой цели."):link_to_ui_disable_condition(m.bar)
m.imageCount=m.bar:switch("Счётчик иллюзий",true,texture("item_manta"),"Число активных иллюзий двойника под управлением скрипта.")
m.finishCD=m.bar:switch("Точные перезарядки",true,texture("item_blink"),"В последнюю секунду показывать десятые доли. Синий индикатор означает нехватку маны.")
m.ribbon=m.bar:switch("Лента кастов",false,texture(D),"Показывать на панели до четырёх подтверждённых применений героя и двойника за последние пять секунд.")
m.x=m.bar:slider("По горизонтали",10,90,74,"%d%%","")
m.y=m.bar:slider("По вертикали",6,92,80,"%d%%","")
local function positionSetting(name)
    local setting=m.bar:slider(name,-1,100000,-1)
    setting:visible_condition(function() return false end)
    return setting
end
m.dragX=positionSetting("HUD X")
m.dragY=positionSetting("HUD Y")
local markers=visualGroups["Статус и диагностика"]
m.comboBadge=markers:switch("Индикатор комбо",true,"","Показывает захват над противником во всех режимах. Если цели нет, показывает поиск или потерю обзора.")
m.hud=markers:switch("Статус над клоном",true,"","Действие и время двойника. В бою видны цель, её здоровье и расстояние. В последние секунды выделяется таймер.")
m.badgeZoom=m.hud:slider("Размер статуса",75,155,100,"%d%%",texture(D),"Масштаб панели над клоном относительно размера надписей на карте.")
m.badgeDetails=m.hud:combo("Строка цели",{"Имя, HP и расстояние","Имя и HP","Скрыть"},1,texture(D),"Меняет только нижнюю строку над клоном.")
m.statusArt=m.hud:combo("Значки действий",{"Dota 2","Font Awesome"},1,texture(D),"Значки для добивания, подхода, осады и сопровождения. Если текстура недоступна, появится символ действия.")
m.offset=m.hud:slider("Высота",15,95,43,nil,"")
m.scale=markers:slider("Размер",75,150,100,"%d%%","","Надписи над героями, радиусы и метки на карте. У панели отдельный масштаб.")
m.debug=markers:switch("Диагностика",false,"","Показывает действия и время расчёта. Записывает нажатие комбо, цель и подтверждения кастов в debug.log.")
local zoneMenu=visualGroups["Радиусы способностей"]
m.zones=zoneMenu:switch("Радиусы и время",true,texture(F),"Стиль поля, его таймер и предпросмотр при наведении. Границы и таймеры Спарков независимы.")
m.drawRing=zoneMenu:switch("Стиль радиусов",true,texture(W),"Оформление границ поля и рун."):link_to_ui_disable_condition(m.zones)
m.ringStyle=m.drawRing:combo("Рисунок радиуса",{"Плавный переход","Свечение","Тонкая линия","Двойной контур","Смена оттенка","Два блика"},1,texture(W),"Стиль контура Magnetic Field и радиуса рун.")
-- NEW_UI_LIB stores the native widget in .ref. Older versions only expose sliders.
do
    local function attach(host,name,color)
        local ref=host.ref or host
        if ref.ColorPicker then return ref:ColorPicker(name,color) end
        if host.color_picker then return host:color_picker(name,color) end
    end
    local function read(ref)
        local c=ref.Get and ref:Get() or ref()
        if not c then return end
        return c.r or c[1],c.g or c[2],c.b or c[3],c.a or c[4] or 255
    end
    function m.pick(host,group,name,r,g,b,mode,names,choice,onPick)
        local ref=attach(host,name,Color(r,g,b,255))
        if ref then
            if (mode or onPick) and ref.SetCallback then
                -- Native combo indices start at zero. Only switch on explicit color changes.
                    ref:SetCallback(function()
                        if onPick then return onPick() end
                        local target=choice or host
                        if target()~=mode then
                            if target.ref and target.ref.Set then target.ref:Set(mode-1)
                            elseif target.set then target:set(mode) end
                        end
                    end,false)
            end
            return function()
                local x,y,z,a=read(ref)
                if x and y and z then return x,y,z,a end
                return r,g,b,255
            end
        end
        local function slider(i,v)
            local label=names and names[i] or (name..({" R"," G"," B"})[i])
            local s=group:slider(label,0,255,v,"%d","")
            if mode then s:visible_condition(function() return (choice or host)()==mode end) end
            return s
        end
        local x,y,z=slider(1,r),slider(2,g),slider(3,b)
        return function() return x() or r,y() or g,z() or b,255 end
    end
end
m.radiusColor=zoneMenu:combo("Палитра радиуса",{"По теме","Голубой","Розовый","Янтарный","Бирюзовый","Свой цвет"},1,texture(W),"Цвет готовых зон. Золотой при активации и красный перед исчезновением сохраняются.")
m.radiusInk=m.pick(m.radiusColor,zoneMenu,"Радиус",80,227,255,6)
m.lineSize=zoneMenu:slider("Толщина границ поля и рун",45,220,90,"%d%%",texture(W))
m.ringAlpha=zoneMenu:slider("Яркость поля и рун",10,100,100,"%d%%",texture(W))
m.ringRate=m.drawRing:slider("Скорость перелива",0,200,100,"%d%%",texture(W))
m.ringLine=zoneMenu:switch("Дуга поля",false,texture(W),"Движущийся блик по границе поля. Таймер включается отдельно."):link_to_ui_disable_condition(m.zones)
m.clockArc=zoneMenu:switch("Время по дуге",true,texture(W),"Остаток времени по часовой стрелке. Работает независимо от движущегося блика.")
m.arcScope=m.clockArc:combo("Где показывать время",{"Поле и Спарки","Только поле","Только Спарки"},1,texture(W))
m.arcSpeed=m.ringLine:slider("Скорость линии",0,200,100,"%d%%",texture(F),"0% — без движения блика. Таймер продолжает работать.")
m.arcLength=m.ringLine:slider("Длина блика",4,32,14,"%d%%",texture(F))
m.arcWidth=zoneMenu:slider("Толщина линии",50,180,105,"%d%%",texture(F),"Толщина дуги поля.")
m.softRadius=zoneMenu:slider("Свечение поля и рун",0,100,47,"%d%%",texture(F),"Мягкая подсветка непосредственно на границе.")
do
local sparksUI=visualGroups["Спарки"]
m.wraiths=sparksUI:switch("Границы Spark Wraith",true,texture(F),"Точный радиус срабатывания. Совпадающие границы объединяются.")
m.sparkLabels=sparksUI:switch("Таймеры Спарков",true,texture(F),"Работает независимо от контура и меток поля.")
m.stackZones=sparksUI:switch("Группировать Спарки",true,texture(F),"Один таймер для Спарков героя и двойника рядом. Совпадающие круги всегда имеют одну метку. +N — ещё N Спарков готовятся.")
m.sparkCD=sparksUI:switch("Перезарядка Спарка",true,texture(F),"Строка КД у ближайшего события для каждого заклинателя. В общей метке — ближайшая перезарядка обоих."):visible_condition(function() return m.sparkLabels() end)
m.stackZones:visible_condition(function() return m.sparkLabels() end)
m.sparkRim=sparksUI:combo("Контур Спарка",{"Чёткий","Мягкое свечение","Пульсация","Световой поток","Две волны","Свет у конца таймера"},2,texture(F),"Эффекты проходят точно по радиусу срабатывания. Толщина не меняет радиус.")
m.sparkMotion=sparksUI:switch("Анимация границы Спарка",true,texture(F),"Отключает движение света и пульсацию. Свечение и время по дуге остаются независимыми."):visible_condition(function() return m.wraiths() end)
m.sparkPhaseFX=sparksUI:switch("Отклик на активацию",true,texture(F),"Мягкое изменение интенсивности при зарядке, активации и исчезновении Спарка. Без новых окружностей."):visible_condition(function() return m.wraiths() and m.sparkMotion() and m.readNumber(m.sparkRim,1,6,2)>1 end)
m.sparkWidth=sparksUI:slider("Толщина границы Спарка",50,200,100,"%d%%",texture(F))
m.sparkOpacity=sparksUI:slider("Яркость границы Спарка",15,100,90,"%d%%",texture(F))
for _,option in ipairs({m.sparkRim,m.sparkWidth,m.sparkOpacity}) do option:visible_condition(function() return m.wraiths() end) end
m.sparkGlow=sparksUI:slider("Ореол границы",0,100,45,"%d%%",texture(F)):visible_condition(function() return m.wraiths() and m.readNumber(m.sparkRim,1,6,2)>1 end)
m.sparkRate=sparksUI:slider("Частота пульсации",10,200,60,"%d%%",texture(F),"Скорость движения световой волны или пульсации."):visible_condition(function() return m.wraiths() and m.sparkMotion() and m.readNumber(m.sparkRim,1,6,2)>1 end)
m.sparkWave=sparksUI:slider("Длина световой дуги",5,40,19,"%d%%",texture(F),"Длина плавного блика в процентах окружности."):visible_condition(function()
    local rim=m.readNumber(m.sparkRim,1,6,2)
    return m.wraiths() and m.sparkMotion() and (rim==2 or rim>=4)
end)

do
    local palette=sparksUI:switch("Цвета Спарков",true,texture(F),"Отдельная палитра для героя и двойника. Выключите для общей палитры радиусов.")
    m.sparkPalette=palette
    local shades={"По теме","Голубой","Фиолетовый","Розовый","Янтарный","Мятный","Красный","Свой цвет"}
    m.sparkTone=palette:combo("Цвет Спарка",shades,1,texture(F),"Цвет контура и метки героя. ")
    m.doubleTone=palette:combo("Цвет Спарка двойника",{"Как у героя","По теме","Голубой","Фиолетовый","Розовый","Янтарный","Мятный","Красный","Свой цвет"},1,texture(D))
    m.sparkInk=m.pick(m.sparkTone,palette,"Спарк",115,221,255,8)
    m.echoInk=m.pick(m.doubleTone,palette,"Двойник",184,125,255,9)
    m.sparkSignal=sparksUI:switch("Сигнальные цвета",true,texture(F),"Золотая граница до активации, красная в последние две секунды. При отключении сохраняется выбранный цвет.")
end

end
zoneMenu=visualGroups["Метки и время"]
m.zoneLabels=zoneMenu:switch("Метки времени",true,texture(F),"Время действия Magnetic Field.")

m.zoneZoom=zoneMenu:slider("Размер меток",75,155,100,"%d%%",texture(F))
local fieldsUI=visualGroups["Magnetic Field и руны"]
m.domes=fieldsUI:switch("Границы Magnetic Field",true,texture(W),"Время действия каждого купола и граница его эффекта.")
m.runes=fieldsUI:switch("Радиус притяжения рун",true,texture(W),"Внешний круг показывает дальность притяжения от центра купола, с учётом уровня способности.")
m.fieldPlane=fieldsUI:switch("Ровная плоскость кругов",true,texture(W),"Купол и радиус рун рисуются в одной горизонтальной плоскости. Выключите для привязки окружностей к высотам карты.")
m.runeScale=m.runes:slider("Коррекция круга рун (визуал)",85,150,100,"%d%%",texture(W),"100% — фактический радиус. Для сопоставления с индикатором клиента можно скорректировать только отрисовку, не меняя логику поля, захвата или кастов.")
m.fieldHelper=fieldsUI:switch("Field Helper",false,texture(W),"Точки притягивания рун для текущего уровня Magnetic Field. ЛКМ ставит купол основным героем. Если точка далеко, герой пойдёт к ней.")
m.fieldClick=m.fieldHelper:switch("Применять по ЛКМ",true,texture(W),"Выключите, чтобы оставить только подсказки.")
m.fieldAlt=m.fieldHelper:switch("Только с Alt",false,texture(W))
m.fieldLimit=m.fieldHelper:slider("Отключить после минуты",0,120,0,"%d",texture(W),"0 — без ограничения.")
m.fieldLevels={}
for i=1,4 do m.fieldLevels[i]=m.fieldHelper:switch("Уровень "..i,true,texture(W)) end
m.fieldPreview=m.fieldHelper:switch("Радиусы при наведении",true,texture(W),"Внутри видна граница купола, снаружи — радиус притяжения. Золотая рамка точки означает, что придётся подойти.")
m.fieldZoom=m.fieldHelper:slider("Размер точек",75,150,100,"%d%%",texture(W))
m.zoneCD=zoneMenu:switch("Перезарядка у зоны",true,texture(D),"Перезарядка Magnetic Field рядом с его таймером.")
m.previewZone=zoneMenu:switch("При наведении",true,"","Показывать область под курсором при выборе способности.")
local style=visualGroups["Оформление HUD"]
m.skin=style:combo("Стиль интерфейса",{"Neverlose","Fatality","Skeet","Valorant","CS2","Apex Legends","Cyberpunk 2077","Overwatch 2","League of Legends","Destiny 2","Smooth"},1,texture(D),"Меняет панель двойника, статус над ним, Спарки и купол. Smooth — тёмное стекло с мягкой тенью и скруглёнными секциями.")
m.panelSize=style:slider("Размер HUD",65,180,100,"%d%%","","Меняет только панель, второй ряд и ленту кастов. Перетаскивайте за верхнюю строку.")
m.palette=style:combo("Цвет HUD",{"Лёд","Фиолетовый","Красный","Бирюзовый","Розовый","Графит","Свой цвет","По стилю"},8,texture(W),"Оттенок подложки и бликов. Сигнальные цвета здоровья, контроля и перезарядок сохраняются.")
m.hudInk=m.pick(m.palette,style,"Оттенок HUD",151,74,247,7,{"Красный канал","Зелёный канал","Синий канал"})
local material=visualGroups["Стекло, блюр и тени"]
m.shadowOn=material:switch("Тени HUD",true,"","Внешние тени панели, статуса и меток. Тень текста настраивается отдельно.")
m.shadowStyle=material:combo("Стиль тени",{"Мягкая объёмная","Тёмная тень","Цветная подсветка"},1,"","Общий многослойный контур, мягкая окружающая тень и контактная тень. Цвет акцента берётся из темы.")
m.shadowQuality=material:combo("Качество тени",{"Экономия","Баланс"},2,"","Баланс: окружающий, направленный и контактный слои. Экономия: только два слоя.")
m.shadowSpread=material:slider("Размах тени",50,180,100,"%d%%","","Ширина мягкой внешней тени. Контактная тень остаётся короткой.")
m.shadowDepth=material:slider("Глубина тени",0,100,65,"%d%%","","Мягкая тень панелей и меток. На 0% тени отключены.")
m.transparency=material:slider("Прозрачность фона",0,100,26,"%d%%","","0% — сплошной фон. 100% — только содержимое. Текст и иконки сохраняют яркость.")
m.glass=material:switch("Жидкое стекло",true,texture(W),"Переливы цвета, свет по краям и отражения в панели и метках. Отключите для однотонной подложки.")
m.blurOn=material:switch("Блюр",true,texture(W),"Настоящее размытие карты. Работает независимо от отражений на стекле.")
m.blur=m.blurOn:slider("Размытие под панелью",0,100,56,"%d%%",texture(W),"Размытие карты под панелью. Для видимого эффекта задайте прозрачность фона от 20 до 60%."):link_to_ui_disable_condition(m.blurOn)
m.blurQuality=m.blurOn:combo("Режим блюра",{"Баланс","Глубокий"},1,texture(W),"Глубокий — более сильный слой, с контролем количества областей за кадр.")
m.blurTags=m.blurOn:switch("Блюр меток",true,texture(F),"Размывает фон статуса двойника, отдельных секций HUD и до четырёх таймеров зон за кадр."):visible_condition(function() return m.blurOn() and m.readNumber(m.blur,0,100,56)>0 end)
m.sheen=m.glass:slider("Яркость бликов",0,100,67,"%d%%",""):visible_condition(function() return m.glass() end)
do
local lettering=visualGroups["Шрифты и текст"]
m.fontFace=lettering:combo("Начертание HUD",{"Обычный","Жирный","Arial"},1,texture(D))

m.foreground=lettering:combo("Цвет текста",{"По теме","Снежный","Мята","Лаванда","Персик","Лёд","Свой цвет"},1,"","Для обычных надписей и таймеров. Предупреждения, здоровье и тёмные цифры на светлом фоне сохраняют сигнальные цвета.")
m.inkScope=lettering:combo("Применить цвет",{"Названия и время","Только названия","Только время"},1,""):visible_condition(function() return m.readNumber(m.foreground,1,7,1)~=1 end)
m.textInk=m.pick(m.foreground,lettering,"Текст",223,239,255,7)
m.textShade=lettering:combo("Тень текста",{"Авто","Включена","Выключена"},1,"","Усиливает читаемость на светлой карте. Тень панели настраивается отдельно.")
end
do
local textUI=visualGroups["Анимация текста"]
m.textFX=textUI:combo("Эффект надписей",{"Выключен","Дыхание","Перелив","Импульс"},3,texture(D),"Перелив и импульс проходят по строке с сохранением её ширины. Учитывает переключатель анимаций HUD.")
m.textScope=textUI:combo("Какие надписи",{"Названия","Таймеры","Названия и таймеры"},1,texture(D))
m.textRate=textUI:slider("Скорость текста",10,220,75,"%d%%",texture(D))
m.textPower=textUI:slider("Сила эффекта",0,100,78,"%d%%",texture(D))
m.textAccent=m.pick(m.textFX,textUI,"Оттенок перелива",114,229,255)
for _,o in ipairs({m.textScope,m.textRate,m.textPower}) do o:visible_condition(function() return m.readNumber(m.textFX,1,4,2)>1 end) end
local lighting=visualGroups["Анимации и переливы"]
m.anim=lighting:switch("Анимации HUD",true,texture(D),"Влияет на обе панели и подсветку предметов. Таймеры и круги работают отдельно.")
m.edgeMotion=m.anim:switch("Перелив рамки",false,texture(W),"Плавный переход цвета в самой рамке. Без добавочных полос.")
m.edgeRate=m.edgeMotion:slider("Скорость контура",0,200,100,"%d%%",texture(W))
m.edgePower=m.edgeMotion:slider("Яркость перелива рамки",0,100,65,"%d%%",texture(W))
m.reflex=m.anim:switch("Блик на стекле",true,texture(W),"Мягкое отражение на панели, таймерах зон и точках Field Helper. Зависит от яркости бликов и скорости анимаций.")
m.signals=m.anim:switch("Отклик панели",true,texture(F),"Короткая подсветка при смене действия двойника, завершении Спарка и наведении на точку купола.")

m.beam=m.anim:combo("Стиль бликов",{"По теме","Маятник","Сканер","Двойной","Пульс"},1,texture(W),"В режиме по теме рисунок света подбирается к панели.")
m.damageTrail=m.anim:switch("Потеря здоровья",true,texture(Q),"Оставляет короткую золотую отметку за полосой здоровья цели.")
m.lockLight=m.anim:switch("Смена цели",true,texture(F),"При смене цели блик проходит над её именем. Портрет остаётся чистым.")
m.expiryLight=m.anim:switch("Последние секунды",true,texture(D),"Выделять только цифры таймера в последние три секунды. Без пульсирующей полосы снизу.")
m.itemLight=m.anim:switch("Готовность предметов",true,texture("item_blink"),"Вспышка после применения и световая волна при окончании перезарядки.")
local barsUI=visualGroups["Анимация полос"]
m.barMotion=barsUI:switch("Анимация полос",true,texture(W),"Динамический свет внутри заполненной части полос здоровья, времени, предметов и перезарядок.")
m.barMode=m.barMotion:combo("Стиль полос",{"По теме","Бегущий блик","Двойной блик","Мягкий пульс","Сегментный свет"},1,texture(W))
m.barSpeed=m.barMotion:slider("Скорость полос",0,200,100,"%d%%",texture(W))
m.barPower=m.barMotion:slider("Яркость полос",0,100,73,"%d%%",texture(W))
m.barSize=m.barMotion:slider("Ширина блика полос",30,180,100,"%d%%",texture(W))
m.lightSpeed=m.anim:slider("Скорость бликов",0,200,100,"%d%%",texture(D),"Скорость анимаций HUD и статуса над клоном. Ноль отключает блики.")
m.glint=m.anim:switch("Движение света",true,"","Блик плавно следует за курсором. Подсветка предмета отмечает подтверждённое применение.")
end
do
    local function advanced() return m.advanced() end
    for _,option in ipairs({
        m.weakAttacker,m.retaliateRange,m.escortRadius,m.saveBlink,m.resumePush,
        m.passCombo,m.predictMove,m.crossControl,m.probe,m.reapply,
        m.fieldLead,m.spread,m.fogSpark,m.interceptImage,m.continueImages,
        m.tpGain,m.radar,m.relief,m.flexMana,m.waveSize,m.finishTower,m.guardCreep,
        m.finishCD,m.imageCount,m.x,m.y,m.statusArt,
        m.arcLength,m.arcSpeed,m.arcWidth,m.ringRate,m.edgeRate,m.edgePower,
        m.damageTrail,m.lockLight,m.expiryLight,m.itemLight,m.barSpeed,m.barPower,m.barSize,m.lightSpeed
    }) do option:visible_condition(advanced) end
end
if not Data.script_is_relevant(HERO) then return {} end

local hero,focus,rules,breaker,items,summons
local copy,session,main,clone,now
local panel={slots={}}
local Combat={}
local frameMods,modTick,rawHas=nil,0,N.HasModifier
local function has(u,id)
    if not u then return false end
    if not frameMods then return rawHas(u,id) end
    local row=frameMods[u]
    if not row then row={} frameMods[u]=row end
    local mark=row[id]
    if mark==modTick then return true end
    if mark==-modTick then return false end
    local value=rawHas(u,id)
    row[id]=value and modTick or -modTick
    return value
end
local Engine={duo={},push={},squad={},hud={}}
function Combat.ability(unit,id)
    local spells=unit and unit.ability_by_name
    return spells and spells[id] or nil
end
function Combat.helping(a)
    return session.saving and (a==main or not session.escape or not session.escape.free)
end
local function actor(unit,profile)
    return {unit=unit,profile=profile,action="Готов",orders={},retry={}}
end
local held={}
local function reset()
    frameMods=nil
    held={}
    panel.pinHeld,panel.fieldPins,panel.fieldHover,panel.pinPoint,panel.pinEnter=nil,nil,nil,nil,nil
    panel.otherSession,panel.otherHero,panel.otherSlots,panel.preview=nil,nil,nil,nil
    panel.blurRetry=nil
    session={owner=hero.ref,shots={},sparks={},casts={},images={},births={},fields={},marks={},defenses={},ethereal={},holds={},hard={},hexLocks={},links={},hits={},skipped={},auto=false}
    main,clone=actor(hero,m.hero),actor(copy,m.double)
end
local function connect()
    local unused,timers
    hero,focus,rules,unused,timers,breaker,items,summons=Data.get(nil,m.hero.items.linkbreaker_items(),m.hero.items,nil,HERO)
    copy=Data.init_hero()
    reset()
    if breaker and type(breaker.timer_for_items)=="table" and type(breaker.is_ability)=="table" and type(breaker.items_to_break_mirror_shield)=="table" then
        breaker.timer_for_items[Q]={projectile_speed=0,cast_animation_time=0.3}
        breaker.is_ability[Q]=true
        local list=breaker.items_to_break_mirror_shield
        local found=false
        for _,id in ipairs(list) do if id==Q then found=true end end
        if not found then list[#list+1]=Q end
    end
    if items and items.custom_condition then
        items.custom_condition.item_black_king_bar=function()
            local owner=rules.override_my_data or hero
            local min=m.readNumber((owner==copy and m.double or m.hero).bkb,0,5,2)
            local a=owner==copy and clone or main
            return min==0 or (a.closeEnemies or 0)>=min
        end
        items.custom_condition.item_mask_of_madness=function()
            local owner=rules.override_my_data or hero
            for _,id in ipairs((owner==copy and m.double or m.hero).spells()) do
                local spell=owner.ability_by_name and owner.ability_by_name[id]
                if spell and A.CanBeExecuted(spell)==-1 and rules.can_cast_ability(owner) then return false end
            end
            return true
        end
    end
end
connect()
Data.add_func_to_reload_variables(connect)
local function alive(u)
    return u and (not Entities or not Entities.Contains or Entities.Contains(u)) and E.IsAlive(u)
end
local function seen(u)
    if not u then return false end
    local cache=session.checking and session.visibility
    if cache and cache[u]~=nil then return cache[u] and alive(u) end
    local visible=alive(u) and not E.IsDormant(u) and (not N.IsVisible or N.IsVisible(u))
    if cache then cache[u]=not not visible end
    return visible
end
local function hostile(u)
    return seen(u) and not N.IsIllusion(u) and not E.IsSameTeam(u,hero.ref)
end
-- A live entity may have no networked HP yet. Never treat missing data as a kill.
function Combat.readHealth(u)
    local n=E.GetHealth(u)
    if type(n)=="number" and n>=0 and n<math.huge then return n end
end
function Combat.maxHealth(u)
    local n=E.GetMaxHealth(u)
    if type(n)=="number" and n>0 and n<math.huge then return n end
end
function Combat.health(u)
    return Combat.readHealth(u) or math.huge
end
local function hp(u)
    local n,cap=Combat.readHealth(u),Combat.maxHealth(u)
    if not n or not cap then return 100 end
    return 100*n/cap
end
local function ground(p)
    if World.GetGroundPosition then return World.GetGroundPosition(p) end
    return Vector(p.x,p.y,World.GetGroundZ(p.x,p.y))
end
local function special(ab,key)
    local f=A.SpecialValue or A.GetLevelSpecialValueForFloat or A.GetLevelSpecialValueFor
    if A.SpecialValue then return A.SpecialValue(ab,key) or 0 end
    return f and f(ab,key,-1) or 0
end
local function speed(u) return math.max(100,N.GetMoveSpeed and N.GetMoveSpeed(u) or 300) end
local function toward(p,q,d)
    return p:Distance2D(q)>0.1 and ground(p:Extend2D(q,d)) or p
end
function Combat.clock(t)
    local f=GameRules and GameRules.GetGameTime
    local game=f and f()
    if type(game)=="number" and game>-math.huge and game<math.huge then return game end
    return t
end
function Combat.zoneTimes(mod,t,duration,limit)
    local clock=Combat.clock(t)
    local born=Modifier.GetCreationTime and Modifier.GetCreationTime(mod)
    local ends=Modifier.GetDieTime and Modifier.GetDieTime(mod)
    local age=type(born)=="number" and clock-born
    local left=type(ends)=="number" and ends-clock
    if not age or not (age>=0 and age<limit) then age=0 end
    if left and left>0 and left<=limit then
        if age+left>limit then age=0 end
        return t-age,t+left
    end
    if duration>0 and duration<=limit then
        if age>=duration then age=0 end
        return t-age,t-age+duration
    end
    return t-age,nil
end
function Combat.snapshot(p)
    return Vector(p.x,p.y,p.z)
end
local function near(u,r,any)
    if not u then if any then return false else return {} end end
    local rows=session.checking and session.nearRows
    local row=rows and rows[u]
    if rows and not row then row={} rows[u]=row end
    local prior=row and row[r]
    if prior then
        if any then return prior.any end
        if prior.list then
            local copy={}
            for i,v in ipairs(prior.list) do copy[i]=v end
            return copy
        end
    end
    local function yes()
        if row then row[r]={any=true} end
        return true
    end
    local list,found
    if not any then list,found={},{} end
    local center=pos(u)
    if Heroes and Heroes.GetAll then
        if session.visibleAt~=now or not session.checking then
            local points={}
            for _,enemy in pairs(Combat.heroes()) do
                if hostile(enemy) then points[#points+1]={ref=enemy,p=pos(enemy)} end
            end
            session.visibleAt,session.visiblePoints=now,points
        end
        for _,v in ipairs(session.visiblePoints) do
            if center:Distance2D(v.p)<=r then
                if any then return yes() end
                if not found[v.ref] then
                    list[#list+1]=v.ref
                    found[v.ref]=true
                end
            end
        end
    end
    if E.GetHeroesInRadius then
        local relation=E.GetTeamNum(u)==hero.team and FOE or ALLY
        for _,v in pairs(E.GetHeroesInRadius(u,r,relation,true) or {}) do
            if (any or not found[v]) and hostile(v) then
                if any then return yes() end
                found[v]=true
                list[#list+1]=v
            end
        end
    end
    if row then
        if any then row[r]={any=false}
        else
            local stored={}
            for i,v in ipairs(list) do stored[i]=v end
            row[r]={any=#list>0,list=stored}
        end
    end
    return list or false
end
local function discover()
    local ult=hero.ability_by_name[D]
    local u=alive(clone.ref) and clone.ref or ult and (not Entities or not Entities.Contains or Entities.Contains(ult)) and CustomEntities.GetTempestDouble(ult)
    if not alive(u) or u==hero.ref then
        if clone.ref and not alive(clone.ref) then
            Combat.dropPending(clone)
            session.auto=false
            session.deathTarget,session.fightUntil=nil,nil
            copy=Data.init_hero()
            clone=actor(copy,m.double)
        end
        if not alive(clone.ref) then return false end
    elseif clone.ref~=u then
        session.manual,session.block,session.paused,session.idlePush=nil,nil,nil,nil
        if clone.ref then
            Combat.dropPending(clone)
            session.deathTarget,session.fightUntil,session.finishEnemy,session.handoff=nil,nil,nil,nil
            copy=Data.init_hero()
        end
        copy:init(u)
        clone=actor(copy,m.double)
        clone.ref=u
        if session.spawnWait or session.summonedAt and now-session.summonedAt<2 then
            clone.born=Combat.clock(now)
        end
        session.spawnWait,main.nextSummon=nil,nil
        if main.pending and main.pending.spell and main.pending.ref==ult then main.pending.applied=true end
        if Data.inventory_update then Data.inventory_update(u) end
    end
    copy:update()
    return true
end
function Combat.lifeTimer(a)
    local clock=Combat.clock(now)
    local left=a.unit.modifier_duration and a.unit:modifier_duration("modifier_kill")
    local function valid(t) return type(t)=="number" and t>0 and t<300 end
    local function read(id)
        local mod=N.GetModifier and N.GetModifier(a.ref,id) or a.unit.modifier and a.unit:modifier(id)
        if not mod then return end
        local born=Modifier and Modifier.GetCreationTime and Modifier.GetCreationTime(mod)
        local ends=Modifier and Modifier.GetDieTime and Modifier.GetDieTime(mod)
        if type(born)=="number" and born>=0 and born<=clock then a.born=born end
        if type(ends)=="number" and valid(ends-clock) then return ends-clock end
        local helper=XHelpers and XHelpers.XModifier
        if helper and helper.GetRemainingTime then
            local t=helper:GetRemainingTime(mod)
            if valid(t) then return t end
        end
    end
    if not valid(left) and (not a.nextRead or now>=a.nextRead) then
        a.nextRead=now+0.12
        left=read("modifier_kill") or read("modifier_arc_warden_tempest_double")
    end
    if valid(left) then
        if not a.life or left>a.life then
            local ult=hero.ability_by_name[D]
            local total=ult and special(ult,"duration")
            if valid(total) and total>=left then a.life=total end
        end
        a.expiry=clock+left
        a.estimated=nil
        if session.telemetry and a.timerLost then Combat.history(a,"Таймер восстановлен") end
        a.timerLost=nil
    elseif not a.expiry then
        local ult=hero.ability_by_name[D]
        if session.summonedAt and now-session.summonedAt<1.6 then a.born=a.born or clock end
        if ult and (not a.nextLife or now>=a.nextLife) then
            a.nextLife=now+0.25
            local age=A.SecondsSinceLastUse and A.SecondsSinceLastUse(ult)
            local total=special(ult,"duration")
            if valid(total) and total>=2 then
                local born=a.born or (valid(age) and age<total and clock-age)
                if born and born+total>clock then a.life,a.expiry,a.estimated=total,born+total,true end
            end
        end
    end
    if session.telemetry and not a.expiry and not a.timerLost then
        Combat.history(a,"Нет данных о времени жизни")
        a.timerLost=true
    end
    session.summonedAt=nil
    return a.expiry and math.max(0,a.expiry-clock) or 0
end
function Combat.heroes()
    if session.heroListAt~=now then
        session.heroListAt,session.heroList=now,Heroes.GetAll() or {}
    end
    return session.heroList
end
local function prepare(a)
    local x=a.unit
    a.ref,a.pos,a.range=x.ref,pos(x.ref) or x.pos,x:attack_range() or (rules.get_attack_range and rules.get_attack_range(x.ref)) or 625
    local observe=a==clone and (m.fight() or m.group() or m.waveManta() or m.siegeManta() or m.waveRisk() or m.convert()) and (session.auto or session.idlePush or m.readNumber(m.idle,1,3,1)==2 or not alive(hero.ref))
    a.enemies=near(a.ref,observe and 2450 or 1650)
    if observe then
        local tracks=a.tracks or {}
        a.tracks=tracks
        for i=#a.enemies,1,-1 do
            local u=a.enemies[i]
            local sample=Combat.sample(tracks[u],u)
            if sample then sample.seen=now end
            tracks[u]=sample
            if a.pos:Distance2D(pos(u))>1650 then table.remove(a.enemies,i) end
        end
        for u,v in pairs(tracks) do if v.seen~=now then tracks[u]=nil end end
    else a.tracks=nil end
    a.towers=Towers.InRadius(a.pos,2100,hero.team,FOE) or {}
    a.ttl=a==clone and Combat.lifeTimer(a) or 0
    a.life=math.max(a.life or 0,a.ttl)
    a.dist,a.threat,a.closeEnemies=math.huge,nil,0
    for _,u in ipairs(a.enemies) do
        local d=a.pos:Distance2D(pos(u))
        if d<=1000 then a.closeEnemies=a.closeEnemies+1 end
        if d<a.dist then a.dist,a.threat=d,u end
    end
    local health=Combat.readHealth(a.ref)
    a.hit=health and a.lastHP and health<a.lastHP
    if health then a.lastHP=health end
    if a.hit then a.hurtAt=now end
end
local function unsafe(a,p)
    for _,t in ipairs(a.towers) do
        if alive(t) and pos(t):Distance2D(p)<math.max(825,(rules.get_attack_range and rules.get_attack_range(t) or 0)+65) then return true end
    end
    return false
end
local function clear(p,q)
    return not GridNav or not GridNav.IsTraversableFromTo or GridNav.IsTraversableFromTo(p,q,false)
end
local function validRef(ref)
    return ref and (not Entities or not Entities.Contains or Entities.Contains(ref))
end
function Combat.state(u,key)
    local flag=Enum.ModifierState and Enum.ModifierState[key]
    return flag and N.HasState and N.HasState(u,flag)
end
function Combat.interactable(u)
    if type(rules.is_interactable)=="function" then return rules.is_interactable(u) end
    return alive(u) and not E.IsDormant(u) and not Combat.state(u,"MODIFIER_STATE_OUT_OF_GAME")
        and not Combat.state(u,"MODIFIER_STATE_UNTARGETABLE") and not has(u,"modifier_invulnerable")
end
function Combat.attackable(src,u)
    if not alive(src) or not seen(u) or E.IsSameTeam(src,u) or N.IsWaitingToSpawn and N.IsWaitingToSpawn(u)
        or N.IsDisarmed and N.IsDisarmed(src) or N.IsStunned and N.IsStunned(src)
        or N.IsAttackImmune and N.IsAttackImmune(u) or N.IsInvulnerable and N.IsInvulnerable(u)
        or Combat.state(src,"MODIFIER_STATE_DISARMED") or Combat.state(src,"MODIFIER_STATE_STUNNED")
        or Combat.state(src,"MODIFIER_STATE_OUT_OF_GAME") or Combat.state(u,"MODIFIER_STATE_OUT_OF_GAME")
        or Combat.state(u,"MODIFIER_STATE_ATTACK_IMMUNE") or Combat.state(u,"MODIFIER_STATE_INVULNERABLE")
        or Combat.state(u,"MODIFIER_STATE_UNTARGETABLE") or has(u,"modifier_invulnerable")
        or has(u,"modifier_ghost_state") or has(u,"modifier_item_ethereal_blade_ethereal") then return false end
    return true
end
function Combat.readAttack(src,u)
    if not Combat.attackable(src,u) then return false end
    if type(rules.can_attack)=="function" then
        local answer=rules.can_attack(src,u)
        if answer~=nil then return answer end
    end
    local r=src==main.ref and main.range or src==clone.ref and clone.range
    if not r and rules.get_attack_range then r=rules.get_attack_range(src) end
    if not r and N.GetAttackRange then
        r=(N.GetAttackRange(src) or 0)+(N.GetAttackRangeBonus and N.GetAttackRangeBonus(src) or 0)
    end
    return pos(src):Distance2D(pos(u))<=(r and r>0 and r or 625)
end
function Combat.canAttack(src,u)
    local actor=src==main.ref and main or src==clone.ref and clone
    if not actor or not frameMods or not u or u~=actor.target then return Combat.readAttack(src,u) end
    if actor.hitFrame~=session.frameTick or actor.hitUnit~=u then
        actor.hitFrame,actor.hitUnit,actor.hitReady=session.frameTick,u,Combat.readAttack(src,u)
    end
    return actor.hitReady
end
function Combat.invalidateActor(u)
    if main.ref==u or main.hitUnit==u then main.hitFrame=nil end
    if clone.ref==u or clone.hitUnit==u then clone.hitFrame=nil end
    if main.ref==u then main.invisAt,main.execFrame=nil,nil end
    if clone.ref==u then clone.invisAt,clone.execFrame=nil,nil end
    if session.barriers then session.barriers[u]=nil end
end
local function itemName(ref)
    local id=A.GetBaseName and A.GetBaseName(ref)
    if id and id~="" then return id end
    return A.GetName and A.GetName(ref)
end
local function slotItem(unit,i)
    if N.GetItemByIndex then
        local ref=N.GetItemByIndex(unit,i)
        if validRef(ref) then return ref end
    end
    local row=Data.item_by_slot and Data.item_by_slot[unit]
    local ref=row and row[i] and row[i].ref
    if validRef(ref) then return ref end
end
local function findItem(a,id)
    if a.lookedAt~=session.frameTick or a.lookupRef~=a.ref then
        a.lookedAt,a.lookupRef,a.lookup=session.frameTick,a.ref,{}
    end
    local old=a.lookup[id]
    if old~=nil then return old or nil end
    local ref=a.unit:item(id,true)
    if not validRef(ref) and N.GetItem then
        ref=N.GetItem(a.ref,id,true)
    end
    if validRef(ref) then a.lookup[id]=ref return ref end
    if a.slotTime~=session.frameTick or a.slotOwner~=a.ref then
        a.slotOwner,a.slotAt=a.ref,now
        a.slotTime,a.slotMap=session.frameTick,{}
        a.slotItems=a.slotItems or {}
        for i=0,5 do
            local item=slotItem(a.ref,i)
            a.slotItems[i]=item
            if item then
                local name=itemName(item)
                if name then a.slotMap[name]=item end
            end
        end
    end
    a.lookup[id]=a.slotMap[id] or false
    return a.slotMap[id]
end
function Combat.inFlight(ab)
    return Data.cast_is_in_flight and Data.cast_is_in_flight(ab) or false
end
function Combat.executable(a,ab)
    if not ab or now<(a.retry[ab] or -math.huge) then return false end
    if not a.execReady or a.execFrame~=session.frameTick then
        a.execFrame,a.execReady=session.frameTick,{}
    end
    local ready=a.execReady[ab]
    if ready==nil then
        ready=false
        if validRef(ab) and A.CanBeExecuted(ab)==-1 and not Combat.inFlight(ab) and not A.IsInAbilityPhase(ab) then
            local cd=A.GetCooldown(ab)
            local charges=A.GetCurrentCharges and A.GetCurrentCharges(ab)
            ready=type(cd)=="number" and cd<=0 or type(charges)=="number" and charges>0 or false
        end
        a.execReady[ab]=ready
    elseif ready and not validRef(ab) then return false end
    if not ready then return false end
    local mana=a.manaFrame==session.frameTick and a.confirmedMana or a.unit.mana
    if type(mana)=="number" and A.GetManaCost and (A.GetManaCost(ab) or 0)>mana then return false end
    return true
end
local function ready(a,id)
    local x=a.unit
    if not alive(a.ref) or Combat.state(a.ref,"MODIFIER_STATE_MUTED") or Combat.state(a.ref,"MODIFIER_STATE_STUNNED") then return end
    local item=findItem(a,id)
    if Combat.executable(a,item) and rules.can_cast_item(x) then return item end
end
local function spell(a,id)
    local ab=a.unit.ability_by_name and a.unit.ability_by_name[id]
    if Combat.executable(a,ab) and rules.can_cast_ability(a.unit) then return Data.init_ability(ab) end
end

-- Some wrappers return no value (or extra results) while a new Double is initializing.
function Combat.point(s)
    local n=s.point and s:point()
    local native=A.GetCastPoint and A.GetCastPoint(s.ref)
    if type(n)~="number" or n<0 or n>=10 then n=0 end
    if type(native)=="number" and native>=0 and native<10 then n=math.max(n,native) end
    return n
end
function Combat.range(s)
    local n=s.range and s:range()
    if type(n)=="number" and n>0 and n<math.huge then return n end
    n=A.GetCastRange and A.GetCastRange(s.ref)
    return type(n)=="number" and n>0 and n<math.huge and n or 0
end
local function delayOut()
    if session.latencyAt==now and session.latency then return session.latency end
    session.latencyAt=now
    session.latency=NetChannel and NetChannel.GetLatency and Enum.Flow and Enum.Flow.FLOW_OUTGOING
        and NetChannel.GetLatency(Enum.Flow.FLOW_OUTGOING) or 0.045
    if type(session.latency)~="number" or not (session.latency>=0 and session.latency<=1) then session.latency=0.045 end
    return session.latency
end
function Combat.charges(ab)
    if Item and Item.GetCurrentCharges then
        local n=Item.GetCurrentCharges(ab)
        if type(n)=="number" and n>0 then return n end
    end
    local n=A.GetCurrentCharges and A.GetCurrentCharges(ab)
    return type(n)=="number" and n>=0 and n or 0
end
function Combat.history(a,what)
    local dev=session.telemetry
    if not dev then return end
    local list=dev.history
    if #list==5 then table.remove(list,1) end
    list[#list+1]={at=now,text=(a==main and "Герой  " or "Клон  ")..what}
end
function Combat.retryItem(a,ab,declined)
    if session.telemetry then
        session.telemetry.retries=session.telemetry.retries+1
        Combat.history(a,"Повтор  "..(itemName(ab) or "предмет"))
    end
    if a.failedItem==ab and now-a.failedAt<1 then a.failCount=a.failCount+1 else a.failCount=1 end
    a.failedItem,a.failedAt=ab,now
    if declined and a.failCount==1 and session.rage then
        a.retry[ab]=now+math.max(0.02,math.min(0.06,delayOut()))
    else
        a.retry[ab]=now+math.min(0.45,math.max(0.06,delayOut()*2+0.02)*math.min(5,a.failCount))
    end
end
Combat.effects={
    item_sheepstick="modifier_sheepstick_debuff",item_bloodthorn=SILENCE,
    item_orchid="modifier_orchid_malevolence_debuff",item_rod_of_atos="modifier_rod_of_atos_debuff",
    item_black_king_bar="modifier_black_king_bar_immune",item_satanic="modifier_item_satanic_unholy"
}
function Combat.faceTime(a,p)
    if not N.GetTimeToFacePosition or p.x==a.pos.x and p.y==a.pos.y then return 0 end
    if a.faceTick~=session.frameTick or a.faceX~=p.x or a.faceY~=p.y or a.faceZ~=p.z then
        a.faceTick,a.faceX,a.faceY,a.faceZ=session.frameTick,p.x,p.y,p.z
        local t=N.GetTimeToFacePosition(a.ref,p)
        a.turnDelay=type(t)=="number" and t>=0 and t<10 and t or 0
    end
    return a.turnDelay or 0
end
function Combat.castLead(a,ab,point,destination)
    local turn=destination and Combat.faceTime(a,destination) or 0
    if point==nil then point=ab and A.GetCastPoint and A.GetCastPoint(ab) end
    if type(point)~="number" or not (point>=0 and point<10) then point=0 end
    return delayOut()+math.min(0.42,turn)+point
end
function Combat.castWindow(a,ab,point,destination)
    local latency=delayOut()
    local response=session.rage and latency<=0.08 and math.max(0.036,0.8*latency+0.024)
        or math.max(0.048,math.min(0.45,latency+0.035))
    return Combat.castLead(a,ab,point,destination)+response
end
function Combat.useAge(ab,sent,previous,t)
    if not A.SecondsSinceLastUse or not sent or type(previous)~="number" then return end
    local age=A.SecondsSinceLastUse(ab)
    if type(age)=="number" and age>=0 and age<=math.max(0,t-sent)+0.012
        and (previous<0 or age<previous) then return age end
end
function Combat.recover(a,ab,u,delay)
    if not u or u~=a.target or not seen(u) or E.IsSameTeam(u,a.ref) then return false end
    a.altCast=a.altCast or {}
    a.altCast[ab]={target=u,expires=now+(delay and 0.30 or 0.65)}
    local gap=session.rage and math.max(0.012,math.min(0.04,delayOut()*0.45)) or math.max(0.03,math.min(0.075,delayOut()*0.7))
    a.retry[ab]=delay and now+gap or nil
    if session.telemetry then
        Combat.history(a,"Повтор приказа")
        report((a==main and "main" or "double").." retry "..tostring(itemName(ab))..(delay and " declined" or " unconfirmed"))
    end
    return true
end
function Combat.cancelCast(a,p,abandon)
    if p.spawn and a==main then
        session.spawnWait,session.summonedAt=nil,nil
        a.nextSummon=now+math.max(0.06,math.min(0.16,delayOut()*1.5))
    end
    if p.hold then
        if p.item=="item_sheepstick" then
            for _,actor in ipairs({main,clone}) do
                if actor.follow and actor.follow.source==p.ref and actor.follow.u==p.target then actor.follow=nil end
            end
        end
        if session.holds[p.target]==p.hold then session.holds[p.target]=nil end
        if session.hard[p.target]==p.hold then session.hard[p.target]=nil end
        local lock=session.hexLocks[p.target]
        if lock and lock.ref==p.ref and lock.expires==p.hold then session.hexLocks[p.target]=nil end
    end
    if p.gift and a.given then a.given[p.gift]=nil end
    if p.mark and session.marks[p.target]==p.mark then session.marks[p.target]=nil end
    if p.itemFlight and session.itemFlights and session.itemFlights[p.target] and session.itemFlights[p.target][p.item]==p.itemFlight then
        session.itemFlights[p.target][p.item]=nil
    end
    if p.ethereal and session.ethereal[p.target]==p.ethereal then session.ethereal[p.target]=nil end
    if p.fog and session.fog==p.fog then session.fog=nil end
    if p.exitTrap and session.exitSpark==p.exitTrap then session.exitSpark=nil end
    if p.trap and p.trap==session.trap then session.trap=nil end
    if p.probe then p.probe.probeUntil,p.probe.retryAt=nil,nil end
    if p.link and session.links[p.target]==p.link then session.links[p.target]=nil end
    if p.field and p.field.pending then
        p.field.deadline=now
        if not p.field.mate then
            for i=#session.fields,1,-1 do
                if session.fields[i]==p.field then table.remove(session.fields,i) break end
            end
        end
    end
    if p.item==PIKE then
        if p.pikeClaim and session.pikeClaims and session.pikeClaims[p.target]==p.pikeClaim then session.pikeClaims[p.target]=nil end
        if a.volley and a.volley.target==p.target and not a.volley.confirmed then
            a.volley,a.pikeFollow=nil,nil
            if session.pushed==p.target then session.pushed,session.pushEnd=nil,nil end
        end
        if p.origin then a.boostUntil=nil end
    end
    if p.item=="item_manta" then
        local w=session.casts[a.ref]
        if w and w.count==0 and w.at<=p.sent then session.casts[a.ref]=nil end
    end
    if abandon or not validRef(p.ref) then return end
    if not p.direct and not p.phase and not p.origin and Combat.recover(a,p.ref,p.routeTarget) then return end
    if p.item then Combat.retryItem(a,p.ref)
    else
        a.retry[p.ref]=now+math.max(0.075,math.min(0.25,2*delayOut()))
        Combat.history(a,"Повтор  "..(itemName(p.ref) or "способность"))
    end
end
function Combat.dropPending(a)
    local p=a.pending
    if p then
        local confirmed=p.applied
        if not confirmed and validRef(p.ref) then
            confirmed=(A.GetCooldown(p.ref) or 0)>0 or p.charges and p.charges>0 and Combat.charges(p.ref)<p.charges
            if not confirmed then confirmed=Combat.useAge(p.ref,p.sent,p.previousUse,Data.curtime)~=nil end
            if not confirmed and p.effect then
                local u=p.target or a.ref
                confirmed=alive(u) and has(u,p.effect)
            end
        end
        if not confirmed then Combat.cancelCast(a,p,true) end
    end
    a.pending,a.altCast,a.follow,a.teleport,a.stopWhenIdle=nil,nil,nil,nil,nil
    a.walk,a.progress,a.landedFor,a.landUntil=nil,nil,nil,nil
    a.volley,a.disengage,a.reassess,a.aimAt=nil,nil,nil,nil
    if session.jump and session.jump.owner==a.ref then session.jump=nil end
end
function Engine.hud.record(a,id)
    if not id or not m.bar() or not m.ribbon() then return end
    local h=session.ribbon or {}
    if #h==4 then table.remove(h,1) end
    h[#h+1]={id=id,at=now,double=a==clone}
    session.ribbon=h
end
local function busy(a)
    a.stage="busy"
    if N.IsChannellingAbility(a.ref) or has(a.ref,"modifier_teleporting")
        or a.teleport and A.IsChannelling and validRef(a.teleport.item) and A.IsChannelling(a.teleport.item) then
        if a.teleport then
            if not a.teleport.confirmed then Engine.hud.record(a,"item_tpscroll") end
            a.teleport.confirmed=true
            a.teleport.channelAt=a.teleport.channelAt or now
        end
        return true
    end
    if has(a.ref,"modifier_item_hurricane_pike_active") or has(a.ref,"modifier_item_forcestaff_active") then return true end
    for _,ab in pairs(a.unit.ability_by_name or {}) do
        if validRef(ab) and A.IsInAbilityPhase(ab) then
            if a.pending and a.pending.ref==ab then a.pending.phase=true end
            return true
        end
    end
    if has(a.ref,"modifier_manta_phase") or has(a.ref,"modifier_item_manta_phase") then
        if a.pending and a.pending.item=="item_manta" then a.pending.applied=true end
        if not a.mantaAt or now-a.mantaAt>0.85 then Engine.squad.begin(a,findItem(a,"item_manta")) end
        a.mantaPhase=true
        return true
    elseif a.mantaPhase then
        a.mantaPhase,a.orders,a.walk,a.mantaResume=nil,{},nil,now+0.4
    end
    if a.teleport then
        local dist=a.pos:Distance2D(a.teleport.origin)
        if not a.teleport.confirmed and dist<400 and now<a.teleport.untilTime then return true end
        if dist<400 then
            a.badLanding,a.badUntil=a.teleport.dest,now+2.5
            if validRef(a.teleport.item) then a.retry[a.teleport.item]=now+0.35 end
            if session.telemetry then Combat.history(a,"ТП не состоялся") end
        end
        a.track=dist>=400 and a.teleport.lane or nil
        if dist>=400 then
            if not a.teleport.confirmed then Engine.hud.record(a,"item_tpscroll") end
            a.walk,a.progress,a.orders,a.pursuit,a.ignored=nil,nil,{},nil,nil
            a.waveCheck,a.localUnits,a.nextCamp,a.landings=nil,nil,nil,nil
            a.reassess,a.disengage,a.badLanding=nil,nil,nil
        end
        if a.track then
            if dist>2250 and m.continueImages() and m.split() then
                for _,i in pairs(session.images) do
                    if i.owner==a.ref and i.push and not i.manual and alive(i.ref) and pos(i.ref):Distance2D(a.pos)>2100 then
                        i.detached=true
                        i.fixedLane=i.track
                    end
                end
            end
            a.fixedLane=(a.teleport.mode or 1)>=3 and a.track or nil
            a.fixedMode=a.teleport.mode
            a.localScan,a.waveSample,a.waveEdge,a.waveSkip,a.waveDanger,a.camp=nil,nil,nil,nil,nil,nil
        end
        a.teleport,a.refresh,a.route,a.pending,a.objective=nil,nil,nil,nil,nil
    end
    local p=a.pending
    if p then
        if p.origin then
            local traveled=a.pos:Distance2D(p.origin)
            p.applied=traveled>100 and (not p.landing or a.pos:Distance2D(p.landing)<155)
            if not p.applied and p.item==PIKE and validRef(p.ref) and (A.GetCooldown(p.ref) or 0)>0
                and traveled>100 and p.landing and traveled>=p.origin:Distance2D(p.landing)*0.48 then p.applied=true end
            if not p.applied and now<p.untilTime then return true end
            if not p.applied then
                a.landedFor,a.landUntil=nil,nil
                if session.jump and session.jump.owner==a.ref then session.jump=nil end
            elseif a.landedFor then a.landUntil=now+0.85 end
        end
        if validRef(p.ref) then
            if A.IsInAbilityPhase(p.ref) then p.phase=true return true end
            if p.volley and has(a.ref,"modifier_item_hurricane_pike_range") then p.applied=true end
            local spent=p.charges and p.charges>0 and Combat.charges(p.ref)<p.charges
            if (p.item or p.spell) and not p.origin and not p.applied then
                p.applied=Combat.useAge(p.ref,p.sent,p.previousUse,now)~=nil
            end
            local cooling=(A.GetCooldown(p.ref) or 0)>0
            if p.item=="item_manta" and (p.applied or cooling) then
                a.mantaResume=now+0.4
                a.retry[p.ref]=now+0.25
            end
            if not p.applied and p.effect and alive(p.target or a.ref) and has(p.target or a.ref,p.effect) then p.applied=true end
            if p.applied then
                a.retry[p.ref]=now+0.25
                if a.failedItem==p.ref then a.failedItem=nil end
            elseif not spent and not cooling then
                local tracked=p.target or p.routeTarget
                local lost=tracked and (not alive(tracked) or not E.IsSameTeam(tracked,hero.ref) and not seen(tracked))
                if p.phase and not p.phaseEnd then
                    p.phaseEnd=now
                    p.untilTime=math.min(p.untilTime,now+math.min(0.10,delayOut()+0.018))
                end
                local stale=p.routeTarget and a.target and p.routeTarget~=a.target and not p.phase
                    and not Combat.inFlight(p.ref) and now-p.sent>=math.max(0.05,delayOut()+0.015)
                if not lost and not stale and now<p.untilTime then return true end
                Combat.cancelCast(a,p)
            elseif a.failedItem==p.ref then a.failedItem=nil end
            if p.applied or spent or cooling then
                if not session.rage and p.item~=PIKE and (p.item or p.spell) and (a.mode=="battle" or a.mode=="escort") then
                    a.offenseAt=now+m.readNumber(m.normalPace,0,160,0)*0.001
                end
                if m.anim() and m.itemLight() then a.lastCast,a.lastCastAt=p.ref,now end
                if m.ribbon() then Engine.hud.record(a,itemName(p.ref)) end
                if session.telemetry then
                    report(string.format("%s confirmed %s %.0fms",a==main and "main" or "double",itemName(p.ref) or "?",1000*(now-p.sent)))
                end
            end
        elseif not p.applied then Combat.cancelCast(a,p) end
        a.pending=nil
    end
    return false
end
local function acknowledge(a,ab,caption)
    if frameMods then
        frameMods[a.ref]=nil
        Combat.invalidateActor(a.ref)
        if a.target then
            frameMods[a.target]=nil
            Combat.invalidateActor(a.target)
        end
    end
    if a.execFrame~=session.frameTick then a.execFrame,a.execReady=session.frameTick,{} end
    a.execReady=a.execReady or {}
    a.execReady[ab]=false
    a.action,a.orders,a.walk=caption,{},nil
    local latency=delayOut()
    a.pending={ref=ab,sent=now,untilTime=now+math.min(0.22,math.max(0.055,latency*2+0.02))}
    return true
end
local function order(a,kind,u,p,ab)
    local issuer=Enum.PlayerOrderIssuer and Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY or 3
    if session.issuing then
        return Player.PrepareUnitOrders(hero.player_ref,kind,u,p,ab,issuer,a.ref,false,false,false,false,SCRIPT_ID)~=false
    end
    session.issuing=true
    local result=Player.PrepareUnitOrders(hero.player_ref,kind,u,p,ab,issuer,a.ref,false,false,false,false,SCRIPT_ID)
    session.issuing=false
    return result~=false
end
function Combat.alternate(a,ab,target)
    local entry=a.altCast and a.altCast[ab]
    if not entry then return false end
    a.altCast[ab]=nil
    return entry.target==target and now<=entry.expires and target==a.target and seen(target)
        and not E.IsSameTeam(a.ref,target) and (A.GetCooldown(ab) or 0)<=0
end
local function use(a,ab,u,caption)
    a.stage="use"
    local count=Combat.charges(ab)
    local previous=A.SecondsSinceLastUse and A.SecondsSinceLastUse(ab)
    local id=itemName(ab)
    if u and Combat.controlAllowed and not Combat.controlAllowed(a,u,id,ab) then return false end
    local effect=Combat.effects[id]
    if effect and has(u or a.ref,effect) then effect=nil end
    local windowTime=Combat.castWindow(a,ab,nil,u and pos(u))
    local result
    local window
    if id=="item_manta" then window=Engine.squad.begin(a,ab,true) end
    local direct=u and u==a.target and O.DOTA_UNIT_ORDER_CAST_TARGET and Combat.alternate(a,ab,u)
    if direct then result=order(a,O.DOTA_UNIT_ORDER_CAST_TARGET,u,nil,ab)
    elseif u then result=A.CastTarget(ab,u)
    elseif id=="item_manta" and a.failedItem==ab and now-a.failedAt<1 and a.failCount%2==1
        and O.DOTA_UNIT_ORDER_CAST_NO_TARGET then
        result=order(a,O.DOTA_UNIT_ORDER_CAST_NO_TARGET,nil,nil,ab)
    else result=A.CastNoTarget(ab) end
    if result==false then
        if window and window.count==0 then session.casts[a.ref]=nil end
        if direct or not Combat.recover(a,ab,u,true) then Combat.retryItem(a,ab,true) end
        return false
    end
    if Data.mark_cast_in_flight then Data.mark_cast_in_flight(ab) end
    acknowledge(a,ab,caption)
    local p=a.pending
    if u and u==a.target then p.routeTarget,p.direct=u,direct end
    p.item,p.charges,p.target,p.effect,p.previousUse=id or true,count,u,effect,previous
    p.untilTime=now+windowTime
    if u and Combat.isControl and Combat.isControl(id) then Combat.reserveHold(a,u,id,ab) end
    if id=="item_manta" then
        p.untilTime=math.max(p.untilTime,now+0.1)
        if window and window.count>0 then p.applied=true end
    end
    return true
end
function Combat.castItemPoint(a,ab,p,u,caption)
    a.stage="item.position"
    if not validRef(ab) or not p or not u or not seen(u) then return false end
    local id=itemName(ab)
    if Combat.controlAllowed and not Combat.controlAllowed(a,u,id,ab) then return false end
    local previous=A.SecondsSinceLastUse and A.SecondsSinceLastUse(ab)
    local count=Combat.charges(ab)
    local duration=Combat.castWindow(a,ab,nil,p)
    local q=ground(p)
    if not q then return false end
    local result
    if A.CastPosition then result=A.CastPosition(ab,q)
    else result=order(a,O.DOTA_UNIT_ORDER_CAST_POSITION,nil,q,ab) end
    if result==false then Combat.retryItem(a,ab,true) return false end
    if Data.mark_cast_in_flight then Data.mark_cast_in_flight(ab) end
    acknowledge(a,ab,caption)
    local pending=a.pending
    pending.item,pending.target,pending.routeTarget,pending.charges,pending.previousUse=itemName(ab),u,u,count,previous
    pending.direct=true
    pending.untilTime=now+duration
    if Combat.isControl and Combat.isControl(id) then Combat.reserveHold(a,u,id,ab) end
    return true
end
function Combat.castSpell(a,s,p,u,caption)
    a.stage="Combat.castSpell"
    local ab=s.ref
    if not validRef(ab) or u and not seen(u) then return false end
    local delay=Combat.castWindow(a,ab,Combat.point(s),u and pos(u) or p)
    local previous=A.SecondsSinceLastUse and A.SecondsSinceLastUse(ab)
    local result
    local name=not u and a.target and itemName(ab)
    local aim=u or ((name==F or name==W) and a.target)
    local kind=u and O.DOTA_UNIT_ORDER_CAST_TARGET or not u and O.DOTA_UNIT_ORDER_CAST_POSITION
    local direct=kind and aim and aim==a.target and Combat.alternate(a,ab,aim)
    if direct then result=order(a,kind,u,p and ground(p),ab)
    elseif u then result=s:cast_target(u) else result=s:cast_position(ground(p)) end
    if result==false then
        if direct or not Combat.recover(a,ab,aim,true) then
            a.retry[ab]=now+math.max(0.06,math.min(0.18,delayOut()*2))
        end
        return false
    end
    acknowledge(a,ab,caption)
    local record=a.pending
    if aim and aim==a.target then record.routeTarget,record.direct=aim,direct end
    record.spell,record.target,record.previousUse=true,u,previous
    record.untilTime=now+delay
    if u and itemName(ab)==Q and not has(u,"modifier_arc_warden_flux") then record.effect="modifier_arc_warden_flux" end
    return true
end
local function castAt(a,s,p,caption)
    return Combat.castSpell(a,s,p,nil,caption)
end
local function reflect(u)
    return u and not m.blade() and has(u,"modifier_item_blade_mail_reflect")
end
local function stop(a,label,force)
    a.action,a.walk=label,nil
    if (force or a.orders.kind) and a.orders.kind~="stop" then
        if order(a,O.DOTA_UNIT_ORDER_HOLD_POSITION) then a.orders={kind="stop"} end
    end
    return true
end
function Combat.rememberWell(u)
    local team=E.GetTeamNum(u)
    if team~=2 and team~=3 then return end
    local p=pos(u)
    if not p or p.x==0 and p.y==0 then return end
    if team==hero.team then session.homeWell=Combat.snapshot(p)
    else session.well=Combat.snapshot(p) end
end
function Combat.resolveWells()
    local data=Data.fountains
    local home=data and data.my and data.my.pos or session.homeWell
    local enemy=data and data.enemy and data.enemy.pos or session.well
    if not (home and enemy) and (not session.nextWells or now>=session.nextWells) then
        session.nextWells=now+4
        if NPCs and NPCs.GetAll then
            if not session.npcScan or now>=session.npcScan then
                session.npcs,session.npcScan=NPCs.GetAll() or {},now+0.12
            end
            for _,u in pairs(session.npcs) do
                if validRef(u) then
                    local name=N.GetUnitName(u)
                    if E.GetClassName(u)=="C_DOTA_Unit_Fountain" or name=="dota_fountain" or name=="npc_dota_fountain" then
                        Combat.rememberWell(u)
                        if session.well and session.homeWell then break end
                    end
                end
            end
        end
        home,enemy=home or session.homeWell,enemy or session.well
    end
    if not home and not enemy then
        local corner=hero.team==3 and 7100 or -7100
        if not session.corner or session.corner.x~=corner then session.corner=ground(Vector(corner,corner,0)) end
        home=session.corner
    end
    if not home or not enemy then
        local ref=home or enemy
        if not session.mirrored or session.mirrored.x~=-ref.x or session.mirrored.y~=-ref.y then
            session.mirrored=ground(Vector(-ref.x,-ref.y,ref.z))
        end
        home,enemy=home or session.mirrored,enemy or session.mirrored
    end
    session.homePoint,session.enemyPoint,session.wellAt=home,enemy,now
end
function Combat.homeWell()
    if not session.homePoint or session.wellAt~=now then Combat.resolveWells() end
    return session.homePoint
end
function Combat.enemyWell()
    if not session.enemyPoint or session.wellAt~=now then Combat.resolveWells() end
    return session.enemyPoint
end
function Combat.pushPath(p,q)
    local f=Combat.enemyWell()
    local x,y=q.x-p.x,q.y-p.y
    local dx,dy=f.x-p.x,f.y-p.y
    local dot=dx*x+dy*y
    if dot<=0 then return true end
    local k=math.min(1,dot/math.max(1,x*x+y*y))
    return (dx-k*x)^2+(dy-k*y)^2>=1450^2
end
local function safeStep(a,q,dive)
    if not q then return false end
    -- Only explicit offensive movement may ignore tower avoidance; the fountain remains excluded.
    if dive then return Combat.pushPath(a.pos,q) end
    if a==clone then
        if not a.diveTarget then
            return a.mode~="lane" and a.mode~="battle" and a.mode~="search" or Combat.pushPath(a.pos,q)
        end
        if not Combat.pushPath(a.pos,q) then return false end
    end
    local x,y=q.x-a.pos.x,q.y-a.pos.y
    local length=math.max(1,x*x+y*y)
    for _,t in ipairs(a.towers) do
        if alive(t) then
            local p=pos(t)
            local dx,dy=p.x-a.pos.x,p.y-a.pos.y
            local k=math.max(0,math.min(1,(dx*x+dy*y)/length))
            local r=math.max(825,(rules.get_attack_range and rules.get_attack_range(t) or 0)+65)
            if (dx-k*x)^2+(dy-k*y)^2<r*r and (k>0 or q:Distance2D(p)<=a.pos:Distance2D(p)) then return false end
        end
    end
    return true
end
local function bypass(a,p,stuck,dive)
    local angle=(math.atan2 or math.atan)(p.y-a.pos.y,p.x-a.pos.x)
    local side=a.turn or 1
    local best,min=nil,math.huge
    for _,offset in ipairs({0.52,0.96,1.42,1.93,2.52}) do
        for _,sign in ipairs({side,-side}) do
            local r=angle+offset*sign
            local q=ground(a.pos+Vector(math.cos(r)*345,math.sin(r)*345,0))
            if clear(a.pos,q) and safeStep(a,q,dive) then
                local score=q:Distance2D(p)+(sign==side and 0 or 70)
                if stuck and offset<0.9 then score=score+450 end
                for _,v in ipairs(a.enemies) do
                    if v~=a.target then score=score+math.max(0,570-q:Distance2D(pos(v)))*2 end
                end
                if score<min then min,best=score,{point=q,side=sign} end
            end
        end
    end
    if best then a.turn=best.side return best.point end
end
local function move(a,p,label,policy)
    local dive=(label=="Погоня" or label=="Сближение" or policy=="field") and Combat.towerDive(a,a.target) or false
    local changed=a.moveDive~=dive
    if changed then
        a.moveDive=dive
        a.walk,a.progress,a.pathFailure=nil,nil,nil
    end
    if policy=="field" then
        if not p or a.pos:Distance2D(p)<8 or not clear(a.pos,p) or not safeStep(a,p,dive)
            or not Combat.pushPath(a.pos,p) then return false end
        local prev=a.orders
        if not changed and prev.kind=="move" and prev.label==label and prev.point:Distance2D(p)<14
            and (N.IsRunning(a.ref) or now-prev.at<0.13) then
            a.action=label
            return true
        end
        if not order(a,O.DOTA_UNIT_ORDER_MOVE_TO_POSITION,nil,p) then return false end
        a.stage,a.action,a.walk="move",label,nil
        a.orders={kind="move",point=Combat.snapshot(p),goal=Combat.snapshot(p),at=now,label=label}
        return true
    end
    a.stage="move"
    local function blocked(reason)
        if policy=="wave" or policy=="camp" then return false end
        return stop(a,reason or "Нет пути")
    end
    if not p then return blocked() end
    local d=a.pos:Distance2D(p)
    if d<40 then return blocked("На месте") end
    local failure=a.pathFailure
    if failure and now<failure.expires and failure.label==label and failure.pos:Distance2D(a.pos)<50
        and failure.goal:Distance2D(p)<65 then return blocked() end
    a.pathFailure=nil
    local prev=a.orders
    local tracker=a.walk
    if not tracker or tracker.label~=label or a.pos:Distance2D(tracker.pos)>=32 then
        tracker={pos=Combat.snapshot(a.pos),since=now,label=label}
        a.walk=tracker
    end
    local rapid=session.rage and (a.mode=="battle" or session.fastWave and a.mode=="lane")
    local stuck=now-tracker.since>=(rapid and 0.38 or 0.58)
    local progress=a.progress
    if not progress or progress.label~=label or progress.goal:Distance2D(p)>245 or now-progress.last>0.8 then
        progress={label=label,goal=Vector(p.x,p.y,p.z),best=d,at=now}
        a.progress=progress
    elseif d<progress.best-55 then
        progress.best,progress.at=d,now
    elseif now-progress.at>(rapid and 0.75 or 1.1) and d>180 then
        stuck=true
        progress.at,progress.best=now,d
        a.route,a.refresh,a.localScan=nil,nil,nil
    end
    progress.last=now
    a.action=label
    if not changed and prev.kind=="move" and prev.label==label then
        local left=a.pos:Distance2D(prev.point)
        local similar=prev.goal:Distance2D(p)<(rapid and 74 or 115) or left>225 and
            toward(a.pos,prev.point,400):Distance2D(toward(a.pos,p,400))<(rapid and 58 or 96)
        local ahead=(prev.point.x-a.pos.x)*(p.x-a.pos.x)+(prev.point.y-a.pos.y)*(p.y-a.pos.y)>0
        if not stuck and prev.detour and left>90 and now-prev.at<0.48 and safeStep(a,prev.point,dive) and prev.goal:Distance2D(p)<400 then
            a.action="Обход"
            return true
        end
        local chase=label=="Погоня" or label=="Кайт"
        if chase and not stuck and ahead and left>24 and prev.point:Distance2D(p)<65 and safeStep(a,prev.point,dive) and
            (N.IsRunning(a.ref) or now-prev.at<(rapid and 0.085 or 0.16)) then return true end
        if not stuck and similar and ahead and left>75 and safeStep(a,prev.point,dive)
            and (N.IsRunning(a.ref) or now-prev.at<(rapid and 0.085 or 0.16)) then return true end
    end
    local q=toward(a.pos,p,math.min(880,d))
    if not clear(a.pos,q) then
        q=nil
        local path=GridNav and GridNav.BuildPath and GridNav.BuildPath(a.pos,p,false) or {}
        for _,v in ipairs(path) do
            local gap=a.pos:Distance2D(v)
            if gap>55 then
                local step=gap>880 and toward(a.pos,v,880) or v
                if clear(a.pos,step) and safeStep(a,step,dive) then q=step elseif q then break end
                if gap>880 then break end
            end
        end
    end
    local detour=false
    if stuck or not safeStep(a,q,dive) then
        if stuck then a.turn=-(a.turn or 1) tracker.since=now end
        q=bypass(a,p,stuck,dive)
        if not q then
            a.pathFailure={label=label,pos=Combat.snapshot(a.pos),goal=Combat.snapshot(p),expires=now+(rapid and 0.075 or 0.14)}
            return blocked()
        end
        detour=true
        a.action="Обход"
    end
    if not order(a,O.DOTA_UNIT_ORDER_MOVE_TO_POSITION,nil,q) then
        a.orders={}
        a.action="Повтор пути"
        return false
    end
    a.orders={kind="move",point=Combat.snapshot(q),goal=Combat.snapshot(p),at=now,label=label,detour=detour}
    return true
end
local function attack(a,u,label)
    a.stage="attack"
    if not alive(u) or not seen(u) then return stop(a,"Нет цели") end
    if not Combat.attackable(a.ref,u) then return stop(a,"Нет атаки") end
    if reflect(u) then return stop(a,"Blade Mail",true) end
    a.action,a.walk=label,nil
    local last=a.orders
    if last.kind=="attack" and last.target==u then
        local point=N.GetAttackAnimationTime and N.GetAttackAnimationTime(a.ref) or 0.3
        local current=N.GetAttackTarget and N.GetAttackTarget(a.ref)
        local rapid=session.rage and (a.mode=="battle" or session.fastWave and a.mode=="lane")
        local retry=rapid and math.max(0.10,math.min(point,delayOut()*2+0.05)) or math.max(0.22,point)
        local age=now-last.at
        local inAttack=N.IsAttacking(a.ref) and (current==u or not current and age<math.max(0.42,point+0.14))
        if age<(rapid and 0.05 or 0.08) or (not current or current==u) and
            (inAttack or age<retry or current==u and age<point or a.shot==u and now<(a.nextAttack or now)) then return true end
    end
    if not order(a,O.DOTA_UNIT_ORDER_ATTACK_TARGET,u) then
        a.action,a.orders="Повтор атаки",{}
        return false
    end
    a.orders={kind="attack",target=u,at=now}
    return true
end

local function safeTarget(u)
    if not u then return false end
    if session.checking and session.safe[u]~=nil then return session.safe[u] and alive(u) end
    local valid=hostile(u) and (not Humanizer or not Humanizer.IsSafeTarget or Humanizer.IsSafeTarget(u))
    if session.checking then session.safe[u]=not not valid end
    return valid
end
function Combat.towerDive(a,u)
    return not not (m.towerDive() and a.mode=="battle" and u and a.target==u and a.diveTarget==u
        and not session.saving and not session.escape and not Combat.helping(a)
        and not (a==main and (session.force or session.yieldMain))
        and not (a==clone and (session.manual or session.block)) and safeTarget(u))
end
function Combat.readBarrier(u)
    if has(u,"modifier_manta_phase") or has(u,"modifier_item_manta_phase") then return "phase" end
    if has(u,"modifier_item_aeon_disk_buff") then return "aeon" end
    if has(u,"modifier_black_king_bar_immune") or has(u,"modifier_item_black_king_bar_immune") then return "immune" end
    if has(u,"modifier_antimage_counterspell") or has(u,"modifier_item_lotus_orb_active") then return "reflect" end
    if N.IsMagicImmune and N.IsMagicImmune(u) then return "immune" end
end
function Combat.barrier(u)
    if not u then return end
    local rows=session.checking and session.barriers
    if not rows then return Combat.readBarrier(u) end
    local value=rows[u]
    if value==nil then
        value=Combat.readBarrier(u) or false
        rows[u]=value
    end
    return value or nil
end
local function protected(u)
    return Combat.barrier(u)~=nil or N.IsLinkensProtected and N.IsLinkensProtected(u)
end
local function attackDamage(src,u)
    if not (N.GetMinDamage and N.GetBonusDamage and N.GetArmorDamageMultiplier) then return 0 end
    return ((N.GetMinDamage(src) or 0)+(N.GetBonusDamage(src) or 0))*(N.GetArmorDamageMultiplier(u) or 1)
end
local function damage(a,u)
    if a.target==u and u then return Combat.physical(a.ref,u) end
    return attackDamage(a.ref,u)
end
local function attackReach(a)
    if a.ttl<=0 then return math.huge end
    local point=N.GetAttackAnimationTime and N.GetAttackAnimationTime(a.ref) or 0.3
    return a.range+math.max(0,(a.ttl-point)*speed(a.ref)-80)
end
local function volley(a)
    local v=a.volley
    local rangeBuff=has(a.ref,"modifier_item_hurricane_pike_range")
    if not v then
        local f=a.pikeFollow
        if f and rangeBuff and f.expires>now and a.target==f.target and safeTarget(f.target) and not reflect(f.target) then
            a.volley=f
            v=f
        else return end
    end
    if not safeTarget(v.target) or reflect(v.target) or now>v.expires then a.volley,a.pikeFollow=nil,nil return end
    if rangeBuff then v.confirmed=true return v.target end
    if has(a.ref,"modifier_item_hurricane_pike_active") or not v.confirmed and now<v.pending then return v.target end
    if v.confirmed then
        -- Resume right after the last actual enhanced attack, without a stop order.
        a.disengage,a.reassess,a.pikeFollow=nil,nil,nil
    end
    a.volley=nil
end
local function landing(a,p,ignore,dive)
    if not p or not dive and unsafe(a,p) or math.abs(a.pos.z-p.z)>120 then return false end
    for _,v in ipairs(a.enemies) do
        if v~=ignore and p:Distance2D(pos(v))<math.min(520,a.pos:Distance2D(pos(v))+65) then return false end
    end
    return true
end
function Combat.pikeReach(a,item)
    local r=special(item,"enemy_cast_range")
    if r<250 or r>800 then r=special(item,"cast_range_enemy") end
    if r<250 or r>800 then r=450 end
    local bonus=N.GetCastRangeBonus and N.GetCastRangeBonus(a.ref)
    return r+(type(bonus)=="number" and bonus>=0 and bonus<10000 and bonus or 0)-5
end
function Combat.pikeLength(item,enemy)
    local n=special(item,enemy and "enemy_push_length" or "push_length")
    if n<300 or n>900 then return enemy and 425 or 600 end
    return n
end
local function pike(a,u,defensive)
    if a.protectAt==now and not defensive or a==main and session.force
        or not defensive and m.predictMove() and Combat.inTransit(a,u) then return false end
    local mode=m.readNumber(a.profile.pike,1,3,3)
    if mode==1 or not defensive and mode~=3 or not safeTarget(u) or not defensive and reflect(u)
        or protected(u) or volley(a) or not rules.can_cast_item(a.unit) then return false end
    local claim=session.pikeClaims and session.pikeClaims[u]
    if has(u,"modifier_item_hurricane_pike_active") or claim and claim.expires>now
        or (session.pushed==u and now<(session.pushEnd or 0)) then return false end
    local item=ready(a,PIKE)
    if not item then return false end
    local q=pos(u)
    local d=a.pos:Distance2D(q)
    if d>Combat.pikeReach(a,item) or d<1 or not defensive and (Combat.health(u)<=damage(a,u) or not Combat.canAttack(a.ref,u)) then return false end
    local length=Combat.pikeLength(item,true)
    local away=toward(a.pos,q,-length)
    if not landing(a,away,u) or not Combat.pushPath(a.pos,away) then return false end
    local pushEnemy=toward(q,a.pos,-length) or q
    local keep=Combat.fieldScore(a.pos,q,0.2)
    local post=Combat.fieldScore(away,pushEnemy,0.30)
    -- Remain in a useful field unless the escape is genuinely urgent.
    if a.target==u and hp(a.ref)>=46 and keep>post+40 then return false end
    if not defensive and (a.boostUntil and now<a.boostUntil or a.landedFor==u and now<a.landUntil
        or m.chain() and Combat.heldTime(u)>0.20) then return false end
    local fresh=not has(a.ref,"modifier_item_hurricane_pike_range")
    if use(a,item,u,"Пика") then
        local latency=delayOut()
        local deadline=now+math.min(0.52,math.max(session.rage and 0.16 or 0.25,latency*2.2+0.12))
        local mark={caster=a.ref,expires=now+math.max(0.38,latency*2+0.22)}
        session.pikeClaims=session.pikeClaims or {}
        session.pikeClaims[u]=mark
        a.pending.pikeClaim,a.pending.volley=mark,fresh
        session.pushed,session.pushEnd=u,mark.expires
        a.volley={target=u,pending=deadline,expires=now+6.05}
        a.pikeFollow=a.volley
        return true
    end
    return false
end
function Engine.duo.chasePike(a,u,d)
    if a.pikeChaseFrame==session.frameTick then return false end
    a.pikeChaseFrame=session.frameTick
    if m.predictMove() and Combat.inTransit(a,u) then a.aimAt=nil return false end
    if a==main and session.force or m.readNumber(a.profile.pike,1,3,3)~=3 or not a.profile.chase() or d<a.range+(session.rage and 75 or 110) or d>a.range+900
        or not E.GetRotation or volley(a) or a.boostUntil and now<a.boostUntil or a.protectAt==now
        or a.dist<410 or a==clone and a.ttl>0 and a.ttl<0.8 then return false end
    local item=ready(a,PIKE)
    if not item then return false end
    local p=pos(u)
    local future=Combat.intercept(a,u,math.min(0.48,0.29+delayOut()))
    if a.aimAt and (a.aimAt~=u or now-a.aimSince>0.72) then a.aimAt=nil end
    if not future or future:Distance2D(p)>310 or a.pos:Distance2D(future)<=a.range+30 then return false end
    local rotation=E.GetRotation(a.ref)
    local dir=rotation and rotation:GetForward()
    if not dir then return false end
    local length=Combat.pikeLength(item,false)
    if d>a.range+length then return false end
    local aim=Combat.pikeAim(a,u,p,future,d,length,dir)
    if not aim then a.aimAt=nil return false end
    if aim.turn then
        if a.pikeTurnRetry and now<a.pikeTurnRetry then return false end
        if not a.aimAt then a.aimAt,a.aimSince=u,now end
        local window=(session.rage and 0.18 or 0.28)+math.min(0.14,delayOut())
        if now-a.aimSince>window then a.aimAt=nil a.pikeTurnRetry=now+0.45 return false end
        local face=toward(a.pos,aim.point,math.min(130,length*0.22))
        return face and move(a,face,"Поворот Pike") or false
    end
    a.aimAt,a.pikeTurnRetry=nil,nil
    if use(a,item,a.ref,"Рывок") then
        a.landedFor,a.landUntil=u,now+1.05
        a.pending.origin=Vector(a.pos.x,a.pos.y,a.pos.z)
        a.pending.landing=aim.point
        a.pending.untilTime=now+(session.rage and 0.27 or 0.34)+2*delayOut()
        a.boostUntil=now+(session.rage and 0.42 or 0.62)
        return true
    end
    return false
end
function Combat.pushActive()
    return has(main.ref,"modifier_item_forcestaff_active") or has(main.ref,"modifier_item_hurricane_pike_active")
end
function Combat.pushHero(a,item,state)
    if session.force or Combat.pushActive() then return false end
    local length=Combat.pikeLength(item,false)
    local origin=Vector(main.pos.x,main.pos.y,main.pos.z)
    if not use(a,item,main.ref,"Спасение") then return false end
    local deadline=now+math.max(0.65,delayOut()*2+0.45)
    session.force={caster=a.ref,fromClone=a==clone,item=item,origin=origin,length=length,at=now,deadline=deadline}
    a.pending.untilTime=math.max(a.pending.untilTime,deadline)
    if state then
        state.used[a.ref]=true
        if a==clone then state.sent=now end
    end
    return true
end
function Combat.updatePush()
    local push=session.force
    if not push then return end
    if not alive(main.ref) then session.force=nil return end
    local active=Combat.pushActive()
    local moved=main.pos:Distance2D(push.origin)
    local spent=validRef(push.item) and (A.GetCooldown(push.item) or 0)>0
    local actor=push.fromClone and clone or main
    if active or spent then
        if actor.pending and actor.pending.ref==push.item then actor.pending.applied=true end
    end
    if active then push.observed=true return end
    local finished=push.observed or spent and moved>=push.length*0.68 and now-push.at>=(session.rage and 0.13 or 0.20)
    if not finished and (now<push.deadline or spent and now<push.at+(session.rage and 0.88 or 1.12)) then return end
    local state=session.escape
    if state then
        if finished or spent then
            state.used[push.caster]=true
            if push.fromClone then
                state.done=true
                state.sent=push.at
                if not finished then state.used[main.ref]=true end
            end
        else
            state.used[push.caster]=nil
            if push.fromClone then state.sent=nil end
        end
    end
    session.force=nil
end
local function forceOut(a,ally)
    if ally.protectAt==now then return false end
    if not E.GetRotation or not ally.threat or ally.dist>480 then return false end
    local item=Combat.escapeTool(a)
    if not item or a.pos:Distance2D(ally.pos)>Combat.allyReach(a,item) or has(ally.ref,"modifier_item_hurricane_pike_active") or has(ally.ref,"modifier_item_forcestaff_active") or N.IsChannellingAbility(ally.ref) then return false end
    local rot=E.GetRotation(ally.ref)
    local dir=rot and rot:GetForward()
    if not dir then return false end
    local length=Combat.pikeLength(item,false)
    local endPos=ground(ally.pos+dir*length)
    if not endPos or endPos:Distance2D(pos(ally.threat))<ally.dist+math.min(300,length*0.5) or not landing(ally,endPos) then return false end
    if ally==main then return Combat.pushHero(a,item,session.escape) end
    return use(a,item,ally.ref,"Спасение")
end
local function danger(a)
    return a.dist<=410 and (a.dist<190 or hp(a.ref)<46 or N.IsAttacking(a.threat)
        or a.hurtAt and now-a.hurtAt<0.45)
end
local supportBuff={item_mjollnir="modifier_item_mjollnir_static",item_sphere="modifier_item_sphere_target"}
function Combat.creepGift(a)
    local afterDeath=a.deathGiftUntil and now<a.deathGiftUntil and not alive(main.ref)
    if a.mode~="lane" or not m.clear("item_mjollnir") or not afterDeath and (a.ttl<=0 or a.ttl>2)
        or a.given and a.given.item_mjollnir or a.nextGift and now<a.nextGift then return false end
    local ab=ready(a,"item_mjollnir")
    if not ab or a.ttl>0 and a.ttl<=(A.GetCastPoint(ab) or 0)+delayOut()+0.04 then return false end
    a.nextGift=now+0.08
    local range=Combat.itemReach(a,ab)
    if range<=0 then range=800 end
    local best,score=nil,-math.huge
    local function consider(u)
        if not seen(u) or not N.IsLaneCreep(u) or not E.IsSameTeam(u,hero.ref) or N.IsWaitingToSpawn(u)
            or has(u,supportBuff.item_mjollnir) or has(u,"modifier_invulnerable") or hp(u)<18 then return end
        local p=pos(u)
        local d=p:Distance2D(a.pos)
        if d>range then return end
        local turn=Combat.faceTime(a,p)
        if a.ttl>0 and a.ttl<turn+delayOut()+(A.GetCastPoint(ab) or 0)+0.04 then return end
        local rank=hp(u)*2+math.min(100,(Combat.readHealth(u) or 0)*0.1)-0.07*d+(N.IsRanged(u) and 0 or 60)
        if N.IsAttacking(u) then rank=rank+90 end
        if a.waveFocus and seen(a.waveFocus) then rank=rank-math.min(900,p:Distance2D(pos(a.waveFocus)))*0.22 end
        if N.GetAttackTarget then
            for _,enemy in ipairs(a.towers) do if alive(enemy) and N.GetAttackTarget(enemy)==u then rank=rank+160 end end
        end
        if rank>score then best,score=u,rank end
    end
    for _,u in pairs(E.GetUnitsInRadius(a.ref,range,ALLY,false) or {}) do consider(u) end
    if not best and NPCs.InRadius then
        for _,u in pairs(NPCs.InRadius(a.pos,range,hero.team,ALLY,false) or {}) do consider(u) end
    end
    if not best then
        for _,entry in ipairs(a.destinations or {}) do if entry.creep then consider(entry.u) end end
    end
    if best and use(a,ab,best,"Щит крипу") then
        a.given=a.given or {}
        a.given.item_mjollnir=true
        a.pending.gift,a.pending.effect="item_mjollnir",supportBuff.item_mjollnir
        return true
    end
    return false
end
function Combat.partingShield(a)
    if a.ttl<=0.15 or a.ttl>2 or not m.gift() or a.target or a.mode~="escort" and a.mode~="lane"
        or not alive(main.ref) or not Combat.interactable(main.ref) or N.IsAttacking(a.ref) then return false end
    for _,id in ipairs(m.support()) do
        local buff=supportBuff[id]
        if buff and not (a.given and a.given[id]) and not has(main.ref,buff) then
            local ab=ready(a,id)
            if ab and a.pos:Distance2D(main.pos)<=Combat.itemReach(a,ab)
                and a.ttl>(A.GetCastPoint(ab) or 0)+delayOut()+0.08 and use(a,ab,main.ref,"Щит") then
                a.given=a.given or {}
                a.given[id]=true
                a.giftIcon,a.pending.gift,a.pending.effect=id,id,buff
                return true
            end
        end
    end
    return false
end
local function rescue(a,ally)
    if not alive(ally.ref) or not Combat.interactable(ally.ref) then return false end
    if danger(ally) and forceOut(a,ally) then return true end
    for _,id in ipairs(m.support()) do
        local ab=ready(a,id)
        if ab and (not supportBuff[id] or not has(ally.ref,supportBuff[id])) and a.pos:Distance2D(ally.pos)<=Combat.itemReach(a,ab) and use(a,ab,ally.ref,"Помощь") then return true end
    end
    return false
end
function Combat.spawnTarget(a)
    local target=session.request
    if not target and m.help() then target=a.target end
    if target and (not safeTarget(target) or reflect(target)) then target=nil end
    if target then return true,target end
    return not not session.spawnRequested,nil
end
function Combat.spawnQueue(a)
    if not m.spawn() then return end
    local ab=a.unit.ability_by_name and a.unit.ability_by_name[D]
    if not validRef(ab) or A.GetLevel and (A.GetLevel(ab) or 0)<=0 then return end
    local cd=math.max(0,A.GetCooldown(ab) or 0)
    if cd>3 or type(a.unit.mana)=="number" and A.GetManaCost and a.unit.mana<(A.GetManaCost(ab) or 0) then return end
    return now+math.max(1.6,cd+1.6+math.min(0.8,delayOut()*2))
end
local function summon(target)
    if not m.spawn() or alive(clone.ref) or main.nextSummon and now<main.nextSummon then return false end
    local waiting=session.spawnWait
    if waiting then
        if now<waiting.untilTime then return false end
        session.spawnWait=nil
    end
    local s=spell(main,D)
    if not s then return false end
    local reach=math.max(0,tonumber(Combat.range(s)) or 0)
    if reach<=0 and A.GetCastRange then reach=math.max(0,A.GetCastRange(s.ref) or 0) end
    local limit=math.max(0,reach-16)
    local origin=main.pos
    local protect=danger(main) or main.dist<320
    local enemy=target and safeTarget(target) and not reflect(target) and target or protect and main.threat
    if enemy and not seen(enemy) then enemy=nil end
    local castPoint=math.max(0,A.GetCastPoint(s.ref) or 0)
    local delay=math.min(0.72,castPoint+delayOut()+0.16)
    local current=enemy and pos(enemy)
    local aim=enemy and Combat.intercept(main,enemy,castPoint+0.12) or Combat.spawnLane()
    aim=aim or origin
    local gap=origin:Distance2D(aim)
    local dx,dy=(aim.x-origin.x)/math.max(1,gap),(aim.y-origin.y)/math.max(1,gap)
    if gap<1 then dx,dy=1,0 end
    local range=math.max(200,main.range or 625)
    local ideal=math.max(205,math.min(range-35,range*(protect and 0.82 or 0.78)))
    local list,distinct,threats,towers={},{},{},{}
    for _,u in ipairs(main.enemies or {}) do
        if u~=enemy and seen(u) then threats[#threats+1]=pos(u) end
    end
    for _,tower in ipairs(main.towers or {}) do
        if alive(tower) then
            towers[#towers+1]={p=pos(tower),r=math.max(825,(rules.get_attack_range and rules.get_attack_range(tower) or 0)+65)}
        end
    end
    local well=Combat.enemyWell()
    local dive=target and target==enemy and (Combat.towerDive(main,target) or m.towerDive()
        and session.explicitCombo and session.request==target and not session.saving and not session.escape)
    local function score(q)
        local travel=origin:Distance2D(q)
        if travel>limit+0.05 or q:Distance2D(well)<1450 or not Combat.pushPath(origin,q) then return end
        if not dive then for _,tower in ipairs(towers) do if q:Distance2D(tower.p)<tower.r then return end end end
        local d=q:Distance2D(aim)
        local cost=d+travel*0.035
        if enemy then
            local actual=q:Distance2D(current)
            cost=math.abs(d-ideal)+math.max(0,d-range+26)*2.25+math.max(0,actual-range)*0.55
                +math.max(0,245-actual)*2.5+math.max(0,150-travel)*0.65
            if protect then cost=cost+math.abs(travel-math.min(390,limit))*0.32 end
            if #session.fields>0 then cost=cost-Combat.fieldScore(q,aim,delay)*0.65 end
            -- A lateral position is useful only when it preserves attack and follow-up range.
            cost=cost+math.max(0,actual-range-160)*0.42
        end
        for _,p in ipairs(threats) do cost=cost+math.max(0,790-q:Distance2D(p))*1.45 end
        return cost
    end
    local function add(q)
        if not q then return end
        local key=math.floor(q.x/8+0.5)..":"..math.floor(q.y/8+0.5)
        if distinct[key] then return end
        distinct[key]=true
        local value=score(q)
        if value then list[#list+1]={p=q,cost=value,seq=#list+1} end
    end
    local function sample(along,side)
        local scale=math.min(1,limit/math.max(1,math.sqrt(along*along+side*side)))
        add(Vector(origin.x+(dx*along-dy*side)*scale,origin.y+(dy*along+dx*side)*scale,origin.z))
    end
    if enemy then
        sample(gap-ideal,0)
        sample(gap-range*0.90,0)
        for _,side in ipairs({-1,1}) do
            sample(gap-ideal*0.79,side*ideal*0.60)
            sample(gap-ideal*0.58,side*ideal*0.80)
        end
        for _,zone in ipairs(session.fields) do
            if zone.ends>now+delay+0.4 then
                local d=origin:Distance2D(zone.pos)
                if d<=limit then add(zone.pos)
                elseif d<limit+zone.r and limit>0 then add(origin:Extend2D(zone.pos,limit)) end
            end
        end
    else sample(gap,0) end
    -- Rank inexpensive planar candidates first; query ground, vision and navigation only in score order.
    local wheel=Combat.spawnAngles
    if not wheel then
        wheel={}
        for i=0,11 do local angle=i*math.pi/6 wheel[#wheel+1]={math.cos(angle),math.sin(angle)} end
        Combat.spawnAngles=wheel
    end
    if limit>1 then
        for _,v in ipairs(wheel) do sample(v[1]*limit,v[2]*limit) sample(v[1]*limit*0.52,v[2]*limit*0.52) end
    end
    add(origin)
    table.sort(list,function(a,b) return a.cost==b.cost and a.seq<b.seq or a.cost<b.cost end)
    local best
    for _,v in ipairs(list) do
        local q=ground(v.p)
        if q and math.abs(q.z-origin.z)<=95 and origin:Distance2D(q)<=limit+0.05
            and (not GridNav or not GridNav.IsTraversable or GridNav.IsTraversable(q))
            and (not FogOfWar or not FogOfWar.IsPointVisible or FogOfWar.IsPointVisible(Vector(q.x,q.y,q.z+24)))
            and (origin:Distance2D(q)<1 or clear(origin,q)) then
            best=q
            break
        end
    end
    if not best then
        main.nextSummon=now+0.11
        return false
    end
    if castAt(main,s,best,"Призыв") then
        session.summonedAt=now
        session.spawnWait={untilTime=now+math.max(1.4,castPoint+delayOut()*2+0.8)}
        main.pending.spawn=true
        if session.spawnRequested then session.spawnDeadline=math.max(session.spawnDeadline or now,session.spawnWait.untilTime+0.2) end
        return true
    end
    main.nextSummon=now+0.08
    return false
end
local controlItems={item_sheepstick=true,item_abyssal_blade=true,item_rod_of_atos=true,item_gungir=true}
local controlMods={"modifier_sheepstick_debuff","modifier_lion_voodoo","modifier_shadow_shaman_voodoo","modifier_rod_of_atos_debuff","modifier_gungnir_debuff","modifier_bashed","modifier_stunned","modifier_knockback"}
function Combat.isControl(id) return not not controlItems[id] end
function Combat.stateDuration(u,states)
    if not N.GetStatesDuration or not next(states) then return 0 end
    local durations=N.GetStatesDuration(u,states,true)
    if type(durations)=="number" then return durations>0 and durations<60 and durations or 0 end
    local left=0
    if type(durations)=="table" then
        for _,v in pairs(durations) do if type(v)=="number" and v>left and v<60 then left=v end end
    end
    return left
end
local controlStates={}
for _,name in ipairs({"STUNNED","HEXED","ROOTED","NIGHTMARED","FEARED","TAUNTED","FROZEN"}) do
    local key=Enum.ModifierState and Enum.ModifierState["MODIFIER_STATE_"..name]
    if key then controlStates[key]=true end
end
function Combat.controlSnapshot(u)
    if not u or not session.checking then return end
    if session.controlFrame~=session.frameTick then
        session.controlFrame,session.controlTimes=session.frameTick,{}
    end
    local entry=session.controlTimes[u]
    if not entry then entry={} session.controlTimes[u]=entry end
    return entry
end
function Combat.eventControlTime(u,hardOnly,hexOnly)
    local row=session.controlEvents and session.controlEvents[u]
    local left=0
    if row then
        for mod,entry in pairs(row) do
            if entry.ends<=now then row[mod]=nil
            elseif (not hardOnly or entry.hard) and (not hexOnly or entry.hex) then left=math.max(left,entry.ends-now) end
        end
        if not next(row) then session.controlEvents[u]=nil end
    end
    return left
end
function Combat.heldTime(u)
    local cached=Combat.controlSnapshot(u)
    if cached and cached.held~=nil then return cached.held end
    local left=math.max(Combat.stateDuration(u,controlStates),Combat.eventControlTime(u,false))
    if N.GetModifier and Modifier and Modifier.GetDieTime then
        local clock=Combat.clock(now)
        for _,id in ipairs(controlMods) do
            local mod=N.GetModifier(u,id)
            local ending=mod and Modifier.GetDieTime(mod)
            if type(ending)=="number" and ending>clock and ending-clock<60 then left=math.max(left,ending-clock) end
        end
    end
    if cached then cached.held=left end
    return left
end
function Combat.impactTime(a,u,id,ab)
    local delay=Combat.castLead(a,ab,nil,pos(u))
    if id=="item_rod_of_atos" then
        local speed=ab and special(ab,"projectile_speed") or 0
        delay=delay+a.pos:Distance2D(pos(u))/(speed>100 and speed or 1500)
    elseif id=="item_gungir" then
        local arm=ab and special(ab,"impact_delay") or 0
        delay=delay+(arm>0 and arm<1 and arm or 0.3)
    end
    return delay
end
function Combat.itemReach(a,ab)
    local r=A.GetCastRange and A.GetCastRange(ab)
    local bonus=N.GetCastRangeBonus and N.GetCastRangeBonus(a.ref)
    if type(r)~="number" or not (r>0 and r<10000) then return 0 end
    return r+(type(bonus)=="number" and bonus>=0 and bonus<10000 and bonus or 0)
end
Combat.defenseItems={item_manta="purge",item_satanic="purge",item_black_king_bar="immune",item_lotus_orb="reflect"}
function Combat.defense(u)
    if not m.adaptive() then
        local barrier=Combat.barrier(u)
        if barrier then return {barrier=barrier} end
        return
    end
    local s=session.defenses[u]
    if s and s.at==now and s.frame==session.frameTick then return s end
    if not seen(u) then return end
    if not s then s={} session.defenses[u]=s end
    if s.at and now-s.at>1.5 then s.probeUntil,s.retryAt,s.cleanUntil,s.items,s.scan=nil,nil,nil,nil,nil end
    local consumed=false
    s.at,s.frame,s.barrier=now,session.frameTick,Combat.barrier(u)
    s.purge,s.immune,s.reflect=false,false,false
    if not s.scan or now>=s.scan then
        local prev=s.items or {}
        s.scan,s.items=now+(session.rage and 0.085 or 0.15),{}
        for i=0,5 do
            local item=slotItem(u,i)
            local kind=item and Combat.defenseItems[itemName(item)]
            if kind then s.items[item]=prev[item] or {kind=kind} end
        end
    end
    local mana=N.GetMana and N.GetMana(u)
    for ab,info in pairs(s.items) do
        if validRef(ab) then
            local available=(A.GetCooldown(ab) or 0)<=0
            if info.kind=="purge" and info.ready and not available then consumed=true end
            if available and (type(mana)~="number" or mana>=(A.GetManaCost(ab) or 0)) then s[info.kind]=true end
            info.ready=available
        end
    end
    local satanic=has(u,"modifier_item_satanic_unholy")
    if s.barrier=="phase" or satanic and not s.satanic or consumed then
        s.cleanUntil=now+0.6
        s.probeUntil=nil
    end
    s.satanic=satanic
    if s.barrier or N.IsChannellingAbility(u) or (session.hard[u] or -math.huge)>now then s.probeUntil=nil end
    return s
end
function Combat.reserveSilence(a,u)
    local reservation={pending=true,expires=math.max(now+0.42,a.pending.untilTime+0.08)}
    session.marks[u],a.pending.mark=reservation,reservation
    if main.follow and main.follow.u==u then main.follow=nil end
    if clone.follow and clone.follow.u==u then clone.follow=nil end
end
function Combat.currentMark(u)
    local mark=session.marks[u]
    if mark and mark.expires and mark.expires<=now then
        session.marks[u]=nil
        return nil
    end
    return mark
end
function Combat.markEvent(u,active)
    if active then session.marks[u]={active=true}
    else session.marks[u]={follow=true,expires=now+1.5} end
end
Combat.blinks={item_blink=1200,item_overwhelming_blink=1200,item_swift_blink=1200,item_arcane_blink=1400}
function Combat.remaining(u,id)
    local mod=N.GetModifier and Modifier and Modifier.GetDieTime and N.GetModifier(u,id)
    local ending=mod and Modifier.GetDieTime(mod)
    if type(ending)~="number" or not (ending>0 and ending<math.huge) then return math.huge end
    return math.max(0,ending-Combat.clock(now))
end
function Combat.thorn(a,u,followOnly,ending)
    local mark=Combat.currentMark(u)
    local s=a.defense
    if s and s.probeUntil and now<s.probeUntil and not N.IsChannellingAbility(u) and not (mark and mark.follow) then return false end
    if has(u,SILENCE) then
        if not mark or not mark.active then Combat.markEvent(u,true) end
        return false
    end
    if mark and mark.active then Combat.markEvent(u,false) mark=session.marks[u] end
    if mark and mark.expires and mark.expires<=now then session.marks[u]=nil mark=nil end
    if mark and mark.pending or followOnly and not (mark and mark.follow) then return false end
    if not m.burst() and ((session.hard[u] or -math.huge)>now or not ending and (has(u,"modifier_sheepstick_debuff") or has(u,"modifier_lion_voodoo"))) then return false end
    if not a.thornEnabled then return false end
    local ab=ready(a,THORN)
    if ab and not protected(u) and not has(u,"modifier_orchid_malevolence_debuff")
        and a.pos:Distance2D(pos(u))<=Combat.itemReach(a,ab) and use(a,ab,u,"Bloodthorn") then
        Combat.reserveSilence(a,u)
        return true
    end
    return false
end
function Combat.chainEnd(a,u)
    if m.burst() or not m.chain() or not a.thornEnabled or volley(a) or Combat.waitInvis(a) or protected(u) then return false end
    local left
    for _,id in ipairs({"modifier_sheepstick_debuff","modifier_lion_voodoo"}) do
        if has(u,id) then left=math.max(left or 0,Combat.remaining(u,id)) end
    end
    if left then
        a.hexTarget,a.hexSeen=u,now
        local ab=ready(a,THORN)
        if not ab or left>Combat.impactTime(a,u,THORN,ab)+0.04 then return false end
    elseif a.hexTarget~=u or now-a.hexSeen>0.35 then return false end
    if not Combat.canOpen(a,a.pos:Distance2D(pos(u))) then return false end
    return Combat.thorn(a,u,false,true)
end
local ETHEREAL="item_ethereal_blade"
function Combat.etherealFlying(u)
    local expires=session.ethereal[u]
    if not expires or not m.ethereal() then return false end
    if now>=expires or has(u,"modifier_item_ethereal_blade_ethereal") then
        session.ethereal[u]=nil
        return false
    end
    return true
end
function Combat.magicItem(id)
    return id=="item_shivas_guard" or id:match("^item_dagon")~=nil
end
local directItems={item_sheepstick="Hex",item_abyssal_blade="Abyssal",item_rod_of_atos="Atos",
    item_orchid="Orchid",item_satanic="Satanic"}
function Combat.ids(value)
    local list,seen={},{}
    if type(value)~="table" then return list end
    for _,id in ipairs(value) do
        if type(id)=="string" and not seen[id] then
            list[#list+1],seen[id]=id,true
        end
    end
    return list
end
function Combat.list(a)
    if not a.list or a.listTick~=session.frameTick then
        a.listTick,a.list=session.frameTick,Combat.ids(a.profile.items.get_all_items_array())
        a.selectedItems=nil
    end
    return a.list
end
function Combat.selectedItem(a,id)
    local list=Combat.list(a)
    if not a.selectedItems then
        local selected={}
        for _,name in ipairs(list) do selected[name]=true end
        a.selectedItems=selected
    end
    return a.selectedItems[id]
end
function Combat.mantaReady(a)
    local mute=Enum.ModifierState and Enum.ModifierState.MODIFIER_STATE_MUTED
    if mute and N.HasState and N.HasState(a.ref,mute) then return end
    local ab=ready(a,"item_manta")
    if ab and (A.GetCooldown(ab) or 0)<=0 and (not A.IsCastable or A.IsCastable(ab,a.unit.mana or 0)) then return ab end
end
function Combat.controlAllowed(a,u,id,ab)
    if not controlItems[id] then return true end
    if not u or not seen(u) or protected(u) then return false end
    local hard=id=="item_sheepstick" or id=="item_abyssal_blade"
    local interrupt=hard and (N.IsChannellingAbility(u) or m.tpHex() and has(u,"modifier_teleporting"))
    -- A pending hard disable is exclusive. A pending root does not stop a real channel.
    if (session.hard[u] or 0)>now or (session.holds[u] or 0)>now and not interrupt then return false end
    local duplicate=id=="item_sheepstick" and (has(u,"modifier_sheepstick_debuff")
        or has(u,"modifier_lion_voodoo") or has(u,"modifier_shadow_shaman_voodoo")
        or Combat.state(u,"MODIFIER_STATE_HEXED") or Combat.eventControlTime(u,true,true)>0)
    if not m.chain() and not duplicate then return true end
    local hardLeft=Combat.hardDuration(u)
    local hardActive=duplicate or Combat.state(u,"MODIFIER_STATE_STUNNED")
        or Combat.state(u,"MODIFIER_STATE_HEXED") or Combat.state(u,"MODIFIER_STATE_NIGHTMARED")
    if not hardActive and N.HasState then
        for flag in pairs(Combat.hardStates) do if N.HasState(u,flag) then hardActive=true break end end
    end
    if not hardActive then
        for _,name in ipairs(Combat.hardMods) do if has(u,name) then hardActive=true break end end
    end
    if hardActive and hardLeft<=0 then return false end
    if hardActive and hardLeft<=Combat.impactTime(a,u,id,ab)+0.1 and N.HasState and N.GetStatesDuration then
        local cached=Combat.controlSnapshot(u)
        local unknown=cached and cached.unknownHard
        if unknown==nil then
            unknown=false
            for flag in pairs(Combat.hardStates) do
                if N.HasState(u,flag) and Combat.stateDuration(u,{[flag]=true})<=0 then
                    unknown=true
                    break
                end
            end
            if cached then cached.unknownHard=unknown end
        end
        if unknown then return false end
    end
    -- A root cannot stop a channel. Do not lose a real interrupt just because a root is active.
    local left=interrupt and hardLeft or math.max(hardLeft,Combat.heldTime(u))
    if not interrupt and left<=0 and Combat.state(u,"MODIFIER_STATE_ROOTED") then return false end
    if not m.chain() and duplicate then left=hardLeft end
    if left<=0 then return true end
    local overlap=m.chain() and m.readNumber(m.chainOverlap,0,100,15)*0.001 or 0
    return left<=Combat.impactTime(a,u,id,ab)+overlap
end
function Combat.setItems(a,target)
    a.stage="Combat.setItems"
    a.defense=Combat.defense(target)
    a.fast={}
    local mode=m.readNumber(a.profile.manta,1,4,1)
    if mode==1 or mode==2 then a.fast.item_manta=Combat.mantaReady(a) end
    a.thornEnabled=false
    local quick=m.quick()
    local list,map={},{}
    local silence=target and (has(target,SILENCE) or has(target,"modifier_orchid_malevolence_debuff"))
    local hex=target and (has(target,"modifier_sheepstick_debuff") or has(target,"modifier_lion_voodoo")
        or (session.hard[target] or -math.huge)>now)
    local mark=Combat.currentMark(target)
    if mark and mark.active and not has(target,SILENCE) then Combat.markEvent(target,false) mark=session.marks[target] end
    local chained=mark and mark.pending and now<mark.expires
    local chain=m.chain()
    local ethereal=m.ethereal()
    local flying=Combat.etherealFlying(target)
    local active=ethereal and has(target,"modifier_item_ethereal_blade_ethereal")
    local shield=N.IsLinkensProtected and N.IsLinkensProtected(target)
    local holdHex=chained or silence
    if not m.burst() and chain and silence and not chained and not hex then
        local id=has(target,SILENCE) and SILENCE or "modifier_orchid_malevolence_debuff"
        holdHex=Combat.remaining(target,id)>Combat.impactTime(a,target,"item_sheepstick",findItem(a,"item_sheepstick"))+0.03
    end
    if m.burst() then holdHex=false end
    local function blocked(id)
        if a.defense and a.defense.barrier and id~="item_black_king_bar" and id~="item_manta" and id~="item_satanic" then return true end
        if Combat.blinks[id] or id==PIKE or id==THORN or id=="item_manta" and mode~=3 then return true end
        if id==ETHEREAL and (active or flying) or flying and Combat.magicItem(id) then return true end
        if id=="item_orchid" then return a.defense and a.defense.probeUntil and now<a.defense.probeUntil or hex or silence or mark and (not mark.expires or now<mark.expires) end
        if not controlItems[id] then return false end
        if (id=="item_sheepstick" or id=="item_abyssal_blade") and holdHex then return true end
        local ab=findItem(a,id)
        return not ab or not Combat.controlAllowed(a,target,id,ab)
    end
    for _,id in ipairs(Combat.list(a)) do
        if id==THORN then a.thornEnabled=true
        elseif not blocked(id) then
            if (quick or m.burst() and id=="item_sheepstick") and directItems[id] and not shield and findItem(a,id) then
                a.fast[id]=ready(a,id)
            elseif id=="item_black_king_bar" and quick then
                if a.closeEnemies>=m.readNumber(a.profile.bkb,0,5,2) and not has(a.ref,"modifier_black_king_bar_immune") then
                    if not (danger(a) or a.hit) then list[#list+1],map[id]=id,true end
                end
            else
                list[#list+1],map[id]=id,true
            end
        end
    end
    if ethereal and map[ETHEREAL] then
        local first
        for i,id in ipairs(list) do
            if id==ETHEREAL then
                if first then table.remove(list,i) table.insert(list,first,id) end
                break
            end
            if not first and Combat.magicItem(id) then first=i end
        end
    end
    a.itemPlan=list
end
function Combat.waitInvis(a)
    if a.invisAt~=session.frameTick then
        a.invisAt,a.waitInvisible=session.frameTick,false
        for _,id in ipairs(Combat.ids(a.profile.items.wait_invis_mods())) do
            if id=="all_invis" and a.unit:is_invisible() or id~="all_invis" and has(a.ref,id) then
                a.waitInvisible=true
                break
            end
        end
    end
    return a.waitInvisible
end
function Combat.needsCleanse(u)
    if has(u,"modifier_black_king_bar_immune") or has(u,"modifier_item_mask_of_madness_berserk") then return false end
    local flags=Enum.ModifierState
    if N.HasState and flags then
        if flags.MODIFIER_STATE_SILENCED and N.HasState(u,flags.MODIFIER_STATE_SILENCED)
            or flags.MODIFIER_STATE_ROOTED and N.HasState(u,flags.MODIFIER_STATE_ROOTED) then return true end
    end
    return has(u,SILENCE) or has(u,"modifier_orchid_malevolence_debuff")
        or has(u,"modifier_rod_of_atos_debuff") or has(u,"modifier_gungnir_debuff")
end
function Combat.dispel(a,active)
    a.stage="Combat.dispel"
    local mode=m.readNumber(a.profile.manta,1,4,1)
    if mode~=1 and mode~=2 or a==clone and Combat.helping(a) then return false end
    if not active and a.mode=="manual" then return false end
    if not Combat.needsCleanse(a.ref) then return false end
    local ab=Combat.mantaReady(a)
    if a.fast then a.fast.item_manta=nil end
    return ab and use(a,ab,nil,"Очищение") or false
end
function Combat.immunity(a)
    if m.quick() and a.closeEnemies>=m.readNumber(a.profile.bkb,0,5,2)
        and (danger(a) or a.hit) and Combat.selectedItem(a,"item_black_king_bar")
        and not has(a.ref,"modifier_black_king_bar_immune") and not Combat.waitInvis(a) then
        local ab=ready(a,"item_black_king_bar")
        if ab and use(a,ab,nil,"BKB") then return true end
    end
    return false
end
function Combat.reserveHold(a,u,id,ab)
    local expires=now+math.max(0.38,Combat.impactTime(a,u,id,ab)+0.20)
    if a.pending and a.pending.ref==ab then expires=math.max(expires,a.pending.untilTime+0.065) end
    session.holds[u]=expires
    if id=="item_sheepstick" or id=="item_abyssal_blade" then
        session.hard[u]=expires
        session.hexLocks[u]=id=="item_sheepstick" and {caster=a.ref,ref=ab,expires=expires} or nil
    end
    if a.pending and a.pending.ref==ab then a.pending.hold=expires end
    if session.controlTimes then session.controlTimes[u]=nil end
end
function Combat.followHex(a,u)
    local mark=Combat.currentMark(u)
    if not m.burst() or has(u,SILENCE) or mark and mark.pending then return end
    local best,min=nil,math.huge
    local function consider(b)
        if not b or b.target~=u or b.teleport or b.volley or not alive(b.ref) or Combat.waitInvis(b) or Combat.helping(b) or N.IsChannellingAbility(b.ref) then return end
        local ab=ready(b,THORN)
        if not ab or b.pos:Distance2D(pos(u))>Combat.itemReach(b,ab) then return end
        if not Combat.selectedItem(b,THORN) then return end
        local t=Combat.impactTime(b,u,THORN,ab)
        if b==a then t=t+math.max(0.055,delayOut()*2) elseif b.pending then t=t+math.max(0,b.pending.untilTime-now) end
        if t<min then min,best=t,b end
    end
    consider(a)
    consider(a.partner)
    if best then best.follow={u=u,source=a.pending and a.pending.ref,untilTime=now+math.max(0.55,min+0.35)} end
end
function Combat.quickTarget(a,u,id,d)
    local ab=a.fast and a.fast[id]
    if not ab or not Combat.executable(a,ab) or not rules.can_cast_item(a.unit) or d>Combat.itemReach(a,ab) or protected(u) then return false end
    if controlItems[id] and not Combat.controlAllowed(a,u,id,ab) then return false end
    a.fast[id]=nil
    if not use(a,ab,u,directItems[id]) then return false end
    if id=="item_sheepstick" then Combat.followHex(a,u) end
    if id=="item_orchid" then
        Combat.reserveSilence(a,u)
    end
    return true
end
function Combat.canOpen(a,d)
    focus.distance=d
    if a.validCombo==nil then
        local valid
        if type(rules.check_combo_target)=="function" then
            valid=rules.check_combo_target()
        end
        if valid==nil then
            valid=focus.ref==a.target and Combat.availableEnemy(a.target) and not protected(a.target)
                and (focus:invul_duration(true) or 0)<=0
        end
        a.validCombo=not not valid
    end
    return a.validCombo
end
function Combat.burst(a,u)
    if not m.burst() or not (a.fast.item_sheepstick or a.thornEnabled and ready(a,THORN))
        or protected(u) or Combat.waitInvis(a) or reflect(u) then return false end
    local d=a.pos:Distance2D(pos(u))
    if not Combat.canOpen(a,d) then return false end
    if Combat.quickTarget(a,u,"item_sheepstick",d) then return true end
    return Combat.thorn(a,u,false)
end
function Combat.openCombo(a,u)
    if not m.quick() or not (a.fast.item_sheepstick or a.fast.item_abyssal_blade or N.IsChannellingAbility(u))
        or protected(u) or volley(a) or Combat.waitInvis(a) then return false end
    local d=a.pos:Distance2D(pos(u))
    if not Combat.canOpen(a,d) then return false end
    local interrupt=N.IsChannellingAbility(u)
    if not interrupt then
        if d<=a.range and Combat.health(u)<=damage(a,u) and Combat.canAttack(a.ref,u) then return false end
        local mark=session.marks[u]
        if mark and mark.follow and a.thornEnabled and now<mark.expires and Combat.thorn(a,u,true) then return true end
    end
    if Combat.quickTarget(a,u,"item_sheepstick",d) or Combat.quickTarget(a,u,"item_abyssal_blade",d) then return true end
    if interrupt then return Combat.thorn(a,u,false) or Combat.quickTarget(a,u,"item_orchid",d) end
    return false
end
function Combat.attackBuff(a,u,d)
    local manta=a.fast.item_manta
    if not (a.fast.item_satanic or manta) or Combat.helping(a) or d>a.range+125
        or Combat.etherealFlying(u) or has(u,"modifier_item_ethereal_blade_ethereal")
        or has(u,"modifier_invulnerable") or not Combat.canAttack(a.ref,u) then return false end
    if d<=a.range and a.fast.item_satanic and hp(a.ref)<50 and not has(a.ref,"modifier_item_satanic_unholy") then
        if use(a,a.fast.item_satanic,nil,"Satanic") then return true end
    end
    if not manta or m.readNumber(a.profile.manta,1,4,1)~=1 or a.ttl>0 and a.ttl<0.7 then return false end
    if m.adaptive() and not danger(a) and Combat.inTransit(a,u) then return false end
    if d>a.range+50 and N.IsRunning(u) then
        local future=Combat.predict(a,u,0.22,0)
        if not future or a.pos:Distance2D(future)>d+20 then return false end
    end
    a.fast.item_manta=nil
    return use(a,manta,nil,"Manta")
end
local FIELD_THINKER={
    modifier_arc_warden_magnetic_field_thinker_evasion=true,
    modifier_arc_warden_magnetic_field_thinker_attack_speed=true,
    modifier_arc_warden_magnetic_field_thinker_attack_range=true,
    modifier_arc_warden_magnetic_field_thinker=true
}
local function inField(u)
    return has(u,"modifier_arc_warden_magnetic_field_attack_speed")
        or has(u,"modifier_arc_warden_magnetic_field_attack_range")
        or has(u,"modifier_arc_warden_magnetic_field_evasion")
end
function Combat.zoneValue(ab,key,lo,hi)
    if not validRef(ab) then return end
    local function read(fn,level)
        if not fn then return end
        local v
        if level then v=fn(ab,key,level) else v=fn(ab,key) end
        if type(v)=="number" and v>=lo and v<=hi then return v end
    end
    local value=read(A.SpecialValue)
    if value then return value end
    local i=math.max(0,(A.GetLevel and A.GetLevel(ab) or 1)-1)
    return read(A.GetLevelSpecialValueForFloat,i) or read(A.GetLevelSpecialValueFor,i)
end
function Combat.sparkRadius(ab)
    return Combat.zoneValue(ab,"radius",50,1200) or Combat.zoneValue(ab,"search_radius",50,1200) or 375
end
local function fieldSize(ab)
    local cached=session.fieldParams and session.fieldParams[ab]
    local level=A.GetLevel and A.GetLevel(ab) or 1
    if cached and cached.level==level and cached.untilTime>Data.curtime then return cached.r,cached.duration end
    local radius=Combat.zoneValue(ab,"radius",80,700) or Combat.zoneValue(ab,"field_radius",80,700) or 300
    local duration=Combat.zoneValue(ab,"duration",0.1,60) or 3+math.max(1,level)
    session.fieldParams=session.fieldParams or {}
    session.fieldParams[ab]={r=radius,duration=duration,level=level,untilTime=Data.curtime+0.12}
    return radius,duration
end
local function fieldCreated(u,mod)
    local caster=Modifier.GetCaster and Modifier.GetCaster(mod)
    local ability=Modifier.GetAbility and Modifier.GetAbility(mod)
    if not caster and validRef(ability) then
        if hero.ability_by_name and ability==hero.ability_by_name[W] then caster=hero.ref
        elseif copy.ability_by_name and ability==copy.ability_by_name[W] then caster=clone.ref
        elseif A.GetOwner then caster=A.GetOwner(ability) end
    end
    if not caster or caster~=hero.ref and caster~=clone.ref or not validRef(u) then return end
    local center=pos(u)
    if not center then return end
    local t=Data.curtime
    local zone,closest
    for i=#session.fields,1,-1 do
        local v=session.fields[i]
        if v.caster==caster then
            if v.thinker==u or v.sources and v.sources[u] then
                zone=v
                break
            end
            local d=v.pos:Distance2D(center)
            if (not v.thinker and t>=v.sent and t-v.sent<1.6 and d<110
                or v.confirmedAt and t-v.confirmedAt<0.12 and d<3) and (not closest or d<closest) then
                zone,closest=v,d
            end
        end
    end
    if not zone then
        local ab=ability
        local owner=caster==hero.ref and hero or copy
        if not validRef(ab) and owner.ability_by_name then ab=owner.ability_by_name[W] end
        if not validRef(ab) then return end
        if session.fieldParams then session.fieldParams[ab]=nil end
        local r,duration=fieldSize(ab)
        zone={caster=caster,sent=t,r=r,duration=duration,ab=ab}
        session.fields[#session.fields+1]=zone
    end
    zone.sources=zone.sources or {}
    local row=zone.sources[u] or {}
    row[Modifier.GetName(mod)]=mod
    zone.sources[u]=row
    if not zone.thinker then
        zone.pos,zone.thinker,zone.pending=Combat.snapshot(center),u,false
        zone.points,zone.orbit=nil,nil
    end
    if not validRef(zone.ab) then zone.ab=ability end
    if not validRef(zone.ab) then
        local owner=caster==hero.ref and hero or copy
        zone.ab=owner.ability_by_name and owner.ability_by_name[W]
    end
    local owner=caster==main.ref and main or clone
    if owner.pending and owner.pending.field==zone then owner.pending.applied=true end
    -- Freeze the pull radius on first confirmed thinker, not on subsequent level-ups.
    if not zone.confirmedAt or not zone.pull or zone.pull<=0 then
        local pull=Combat.pullRadius(zone.ab)
        if pull>0 then zone.pull=pull else zone.pull=zone.pull or 0 end
    end
    local start,ends=Combat.zoneTimes(mod,t,zone.duration,zone.duration+2)
    if not zone.confirmedAt or Modifier.GetName(mod)=="modifier_arc_warden_magnetic_field_thinker_evasion" then
        zone.confirmedAt,zone.start,zone.ends=zone.confirmedAt or t,start,ends or start+zone.duration
    end
end
local function updateFields()
    for i=#session.fields,1,-1 do
        local z=session.fields[i]
        local drop=now>=z.ends
        if not drop and z.thinker and not validRef(z.thinker) then
            repeat
                z.sources[z.thinker]=nil
                z.thinker=next(z.sources)
            until not z.thinker or validRef(z.thinker)
            drop=not z.thinker
        end
        if z.pending then
            local ab=z.ab
            local valid=validRef(ab)
            local age=valid and Combat.useAge(ab,z.sent,z.previousUse,now)
            if valid and A.IsInAbilityPhase(ab) then
                z.deadline=now+0.25
            elseif valid and (age or (A.GetCooldown(ab) or 0)>0) then
                z.pending=false
                z.start=age and math.max(z.sent,now-age) or math.min(now,z.start)
                if not z.pull or z.pull<=0 then z.pull=Combat.pullRadius(ab) end
                local owner=z.caster==main.ref and main or z.caster==clone.ref and clone
                if owner and owner.pending and owner.pending.field==z then owner.pending.applied=true end
                z.ends=z.start+z.duration
            elseif now>=z.deadline or not alive(z.caster) then
                drop=true
            end
        end
        if drop then
            local mate=z.mate
            if z.pending and mate and mate.ends>now+0.55 and alive(z.caster) and alive(mate.caster)
                and main.target==z.target and clone.target==z.target and clone.joined and mate.protect
                and mate.pos:Distance2D(main.pos)<mate.r and not mate.retried then
                mate.retried,mate.paired,mate.second,mate.partner=true,nil,z.pos,z.caster
            end
            table.remove(session.fields,i)
        else z.liveAt=now end
    end
end
function Combat.inTransit(a,u)
    if a.transitFrame==session.frameTick and a.transitTarget==u then return a.transit end
    local v=a.watch
    local active=v and v.u==u and v.unstable and now<v.unstable
    if not active and seen(u) then
        active=has(u,"modifier_item_forcestaff_active") or has(u,"modifier_item_hurricane_pike_active")
        if not active and N.GetUnitName(u)=="npc_dota_hero_slark" then
            local leap=N.GetAbility and N.GetAbility(u,"slark_pounce")
            active=has(u,"modifier_slark_pounce") or validRef(leap) and A.IsInAbilityPhase(leap)
        end
    end
    a.transitFrame,a.transitTarget,a.transit=session.frameTick,u,not not active
    return a.transit
end
function Engine.duo.fieldRoute(a)
    local u=a.target
    if not u or not m.fieldLead() then return end
    if not seen(u) or reflect(u) then return false end
    local origin,p=a.pos,pos(u)
    local d=origin:Distance2D(p)
    local urgent=danger(a) and a.threat~=u
    if urgent then return end
    if d>a.range+145 then return false end
    local ab=Combat.ability(a.unit,W)
    if not validRef(ab) then return end
    local delay=Combat.castLead(a,ab,nil,p)
    local wind=N.GetAttackAnimationTime and N.GetAttackAnimationTime(a.ref) or 0.3
    local shot=math.min(1.05,math.max(delay,(a.nextAttack or now)-now)+wind)
    if a.ttl>0 and a.ttl<shot+0.04 then return false end
    local heldFor=Combat.heldTime(u)
    local moving=N.IsRunning(u) and not N.IsChannellingAbility(u) and heldFor<shot
    if heldFor<shot and Combat.inTransit(a,u) then return false end
    if d<1 then return end
    local future=p
    local lateral,rate=0,0
    if moving then
        local sample=a.motion
        if sample and sample.u==u and sample.turnUntil and now<sample.turnUntil then return false end
        local t=math.max(0.06,shot-heldFor)
        local pred=Combat.predict(a,u,t,0)
        if not pred or pred:Distance2D(p)<1 then
            local rot=E.GetRotation and E.GetRotation(u)
            local dir=rot and rot:GetForward()
            if dir then pred=p+Vector(dir.x,dir.y,0)*(speed(u)*t) end
        end
        if pred then
            local length=p:Distance2D(pred)
            if length>speed(u)*t*1.6+45 then return false end
            if length>1 then
                future=toward(p,pred,math.min(length,speed(u)*t))
                local dx,dy=future.x-p.x,future.y-p.y
                rate=((p.x-origin.x)*dx+(p.y-origin.y)*dy)/(d*t)
                lateral=math.abs((p.x-origin.x)*dy-(p.y-origin.y)*dx)/(d*t)
            end
        end
    end
    local projected=origin:Distance2D(future)
    local walk=math.max(0,projected-a.range+12)
    if walk>0 then
        local gain=speed(a.ref)-math.max(0,rate)
        if gain<=35 or walk>math.min(145,gain*0.43) or a.ttl>0 and a.ttl<=shot+walk/gain then return false end
    end
    local chasing=rate>50 or lateral>90 and projected>a.range*0.65
        or N.IsRunning(a.ref) and d>a.range*0.59 and rate>=-45 or d>a.range
    if not chasing or d<math.min(255,a.range*0.43) then return end
    if not clear(p,future) then future=p end
    if not Combat.pushPath(origin,future) then return false end
    return {aim=future,walk=walk,rate=rate,projected=projected,
        contact=toward(origin,future,math.min(projected,walk+math.min(95,math.max(0,shot-delay)*speed(a.ref)*0.4)))}
end
function Engine.duo.route(a)
    if a.routeTick~=session.frameTick or a.routeTarget~=a.target then
        a.routeTarget,a.routeTick=a.target,session.frameTick
        a.castRoute=Engine.duo.fieldRoute(a)
    end
    return a.castRoute
end
function Combat.fieldPointValid(q,anchor)
    return q and anchor and type(q.z)=="number" and type(anchor.z)=="number"
        and math.abs(q.z-anchor.z)<=125 and (not GridNav or not GridNav.IsTraversable or GridNav.IsTraversable(q))
end
function Engine.duo.forwardField(a,other,route,r,reach,shared)
    local origin,aim=a.pos,route.aim
    local length=math.min(reach,r*0.79,math.max(r*0.44,route.walk+speed(a.ref)*0.63))
    if N.IsRanged(a.target) then
        length=math.min(length,math.max(0,math.min(origin:Distance2D(pos(a.target)),route.projected)-r-18))
    end
    local function fit(q)
        if not Combat.fieldPointValid(q,origin) or q:Distance2D(origin)>math.min(reach,r*0.92) or not clear(origin,q)
            or route.contact and q:Distance2D(route.contact)>r*0.92 then return false end
        return Combat.pushPath(origin,q)
    end
    local point=toward(origin,aim,length)
    if point and shared and other.target==a.target and point:Distance2D(other.pos)>r*0.9 then
        local gap=origin:Distance2D(other.pos)
        local mid=toward(origin,other.pos,gap*0.5)
        local q=mid and toward(mid,aim,math.max(0,math.min(length,r*0.90-gap*0.5)))
        if fit(q) and q:Distance2D(other.pos)<r*0.95 and q:Distance2D(aim)<origin:Distance2D(aim) then return q end
    end
    if fit(point) then return point end
    point=toward(origin,aim,length*0.5)
    if fit(point) then return point end
    local d=origin:Distance2D(aim)
    if d>1 then
        local dx,dy=(aim.x-origin.x)/d,(aim.y-origin.y)/d
        local best,score=nil,math.huge
        for _,sign in ipairs({-1,1}) do
            local q=ground((point or origin)+Vector(-dy*sign*r*0.23,dx*sign*r*0.23,0))
            if q and fit(q) then
                local cost=q:Distance2D(route.contact or origin)
                if shared and other.pos then cost=cost+math.max(0,q:Distance2D(other.pos)-r*0.9)*2 end
                if cost<score then best,score=q,cost end
            end
        end
        if best then return best end
    end
    if route.walk<=0 and fit(origin) then return origin end
end
function Engine.duo.forwardPair(a,b,route,r,reach,otherR,otherReach,first)
    local center=main.pos
    local axis=route.aim
    local len=center:Distance2D(axis)
    if len<1 then return end
    local dx,dy=(axis.x-center.x)/len,(axis.y-center.y)/len
    local radius=math.min(r,otherR)
    local lead=radius*0.46
    if N.IsRanged(main.target) then lead=math.min(lead,math.max(0,len-radius-20)) end
    local mid=toward(center,axis,lead)
    if not mid or not clear(center,mid) or not Combat.pushPath(center,mid) then return end
    local margin=math.min(m.readNumber(m.coverInset,3,70,26),radius*0.23)
    local maxSide=math.sqrt(math.max(0,(radius-margin)^2-lead^2))
    local function try(side)
        side=math.max(-maxSide,math.min(maxSide,side))
        local shift=Vector(-dy*side,dx*side,0)
        local p=ground(mid+shift)
        if not Combat.fieldPointValid(p,center) or p:Distance2D(a.pos)>reach or p:Distance2D(center)>r-8
            or route.contact and p:Distance2D(route.contact)>r-8 then return end
        local q=first and first.pos or ground(mid-shift)
        if not q or not first and not Combat.fieldPointValid(q,center) then return end
        if first then
            if p:Distance2D(q)<radius*1.18 or q:Distance2D(center)>otherR-4 or q:Distance2D(mid)>otherR-12 then return end
        elseif b.pos:Distance2D(q)>otherReach or center:Distance2D(q)>otherR-8 then return end
        return p,q
    end
    local p,q=try(radius*0.77)
    if not p then p,q=try(-radius*0.77) end
    if not p then p,q=try(radius*0.65) end
    if not p then p,q=try(-radius*0.65) end
    if not p then p,q=try(radius*0.57) end
    if not p then p,q=try(-radius*0.57) end
    return p,q
end
local function partnerField(a,b,protect)
    if not a.target or b.target~=a.target or not b.profile.spells(W) or
        not b.pos or not alive(b.ref) or N.IsChannellingAbility(b.ref) or
        not protect and b.pos:Distance2D(pos(a.target))>b.range then return end
    local ab=Combat.ability(b.unit,W)
    if Combat.executable(b,ab) and not b.teleport and not b.volley and not Combat.helping(b)
        and not has(b.ref,"modifier_teleporting") and rules.can_cast_ability(b.unit) then return ab end
end
local function wantPair(a,mode,gap,r)
    if mode~=1 or gap>r*3.1 then return false end
    if gap>r*1.7 then return true end
    local count=0
    for _,u in ipairs(a.enemies) do
        if N.IsRanged(u) and N.IsAttacking(u) and a.pos:Distance2D(pos(u))<1100 then
            count=count+1
            if count>=2 then return true end
        end
    end
    return false
end
local function jointField(a,b,r,reach,mode)
    local ab=partnerField(a,b)
    if not ab then return end
    local gap=a.pos:Distance2D(b.pos)
    local radius=math.min(r,(fieldSize(ab)))
    if not wantPair(a,mode,gap,radius) then return end
    local mid=toward(a.pos,b.pos,gap*0.5)
    local dx,dy=a.pos.x-b.pos.x,a.pos.y-b.pos.y
    if gap<1 then
        local enemy=pos(a.target)
        dx,dy=enemy.x-a.pos.x,enemy.y-a.pos.y
        if dx*dx+dy*dy<1 then dx,dy=1,0 end
    end
    if gap<radius*1.15 then dx,dy=-dy,dx end
    local offset=radius*0.68/math.sqrt(dx*dx+dy*dy)
    local delta=Vector(dx*offset,dy*offset,0)
    local first,second=ground(mid+delta),ground(mid-delta)
    local other=Data.init_ability(ab)
    if not other or first:Distance2D(a.pos)>math.min(reach,r*0.9)
        or second:Distance2D(b.pos)>math.min(math.max(0,Combat.range(other)-8),radius*0.9) then return end
    return first,second
end
local function sendField(a,s,p,r,duration,point,other,second,join,protect)
    if not p or not a.pos then return false end
    local reach=Combat.range(s)
    if a.target and safeTarget(a.target) and (a.mode=="battle" or a.mode=="escort") then
        local q=ground(p)
        local anchor=protect and main.pos or a.pos
        if not Combat.fieldPointValid(q,anchor) then return false end
        p=q
    end
    if a.pos:Distance2D(p)>reach+0.05 then return false end
    local arrival=Combat.castLead(a,s.ref,point,p)
    local start=now+arrival
    if a.ttl and a.ttl>0 and a.ttl<=arrival+0.03 or join and join.ends<=start+0.06 then return false end
    local previousUse=A.SecondsSinceLastUse and A.SecondsSinceLastUse(s.ref)
    local zone={caster=a.ref,ab=s.ref,pos=Combat.snapshot(p),r=r,pull=Combat.pullRadius(s.ref),duration=duration,sent=now,start=start,
        pending=true,previousUse=previousUse,deadline=start+0.28,ends=start+duration,
        second=second,partner=second and other.ref,target=a.target,protect=protect}
    if protect then
        zone.moving=not not Engine.duo.route(main)
        if not zone.moving then zone.anchor=Combat.snapshot(main.pos) end
    end
    local list=session.fields
    list[#list+1]=zone
    if not castAt(a,s,p,"Поле") then
        for i=#list,1,-1 do if list[i]==zone then table.remove(list,i) break end end
        return false
    end
    a.pending.field=zone
    if zone.thinker then a.pending.applied=true end
    zone.deadline=math.max(zone.deadline,a.pending.untilTime+0.06)
    if join then
        join.second,join.paired,join.target=nil,true,a.target
        if protect then join.anchor,zone.mate,join.protect=zone.anchor,join,true end
    end
    return true
end
local function edgeOffset(r)
    return r-math.min(r*0.23,m.readNumber(m.coverInset,3,70,26))
end
local function coverPoints(a,b,r,reach,ab)
    local center=main.pos
    local otherR=fieldSize(ab)
    local partner=Data.init_ability(ab)
    if not partner then return end
    local otherReach=math.max(0,Combat.range(partner)-8)
    local first,second=edgeOffset(r),edgeOffset(otherR)
    if N.IsRunning(main.ref) then
        local lead=math.min(0.19,delayOut()+(A.GetCastPoint(ab) or 0)*0.5)
        local travel=math.min(85,speed(main.ref)*lead)
        local inset=math.max(m.readNumber(m.coverInset,3,70,26),22,travel*travel/math.max(1,math.min(r,otherR))+8)
        first,second=math.max(r*0.82,r-inset),math.max(otherR*0.82,otherR-inset)
    end
    local threat=main.threat or main.target
    local function try(axis,sign)
        if axis:Distance2D(center)<1 then return end
        local p=toward(center,axis,-first*sign)
        local q=toward(center,axis,second*sign)
        if Combat.fieldPointValid(p,center) and Combat.fieldPointValid(q,center)
            and a.pos:Distance2D(p)<=reach and b.pos:Distance2D(q)<=otherReach then return p,q end
    end
    local enemy=pos(threat)
    local p,q
    if N.IsRunning(main.ref) and E.GetRotation then
        local rot=E.GetRotation(main.ref)
        local dir=rot and rot:GetForward()
        if dir then
            local cross=center+Vector(-dir.y*100,dir.x*100,0)
            p,q=try(cross,1)
            if not p then p,q=try(cross,-1) end
        end
    end
    if not p then p,q=try(enemy,1) end
    if not p then
        local side=center+Vector(center.y-enemy.y,enemy.x-center.x,0)
        p,q=try(side,1)
        if not p then p,q=try(side,-1) end
    end
    if not p then p,q=try(enemy,-1) end
    if not p then p,q=try(clone.pos,a==main and 1 or -1) end
    if not p then
        for i=0,23 do
            local angle=i*math.pi/12
            p,q=try(center+Vector(math.cos(angle)*100,math.sin(angle)*100,0),1)
            if p then break end
        end
    end
    return p,q
end
function Combat.recenter(a)
    if a~=main or not m.recenter() or a.teleport or session.force or a.pending or a.dist>a.range
        or N.IsChannellingAbility(a.ref) or a.target and Engine.duo.windingUp(a,a.target,a.dist) then return false end
    for _,zone in ipairs(session.fields) do
        local anchor=zone.anchor
        if anchor and zone.target==a.target and zone.ends>now+0.45 and not zone.pending and (zone.second or zone.mate) then
            local gap=a.pos:Distance2D(anchor)
            local mate=zone.mate
            local outside=a.pos:Distance2D(zone.pos)>=zone.r or mate and a.pos:Distance2D(mate.pos)>=mate.r
            local limit=m.fieldPosition() and math.min(90,m.readNumber(m.fieldStep,60,420,190)) or 90
            if outside and gap>=40 and gap<=limit and (not mate or mate.ends>now+0.45 and mate.liveAt==now)
                and anchor:Distance2D(pos(a.target))<=a.range-10 and (Combat.towerDive(a,a.target) or not unsafe(a,anchor)) and clear(a.pos,anchor)
                and (not a.returnAt or now-a.returnAt>0.6) then
                a.returnAt=now
                return move(a,anchor,"Под купол","field")
            end
        end
    end
    return false
end
function Combat.adjustCover(a,first,desired,enemy,r,reach)
    local center=main.pos
    local offset=math.min(r-2,math.max(r*0.68,center:Distance2D(desired)))
    local gap=center:Distance2D(a.pos)
    local limit=math.min(first.r,r)*0.82
    local enemyOutside=enemy:Distance2D(first.pos)>first.r
    local best,min=nil,math.huge
    local function consider(q)
        q=q and ground(q)
        if not Combat.fieldPointValid(q,center) or center:Distance2D(q)>=r or a.pos:Distance2D(q)>reach+0.01 then return end
        local sep=q:Distance2D(first.pos)
        if sep<limit then return end
        local penalty=(enemyOutside or q:Distance2D(enemy)>r) and 0 or r*4
        local score=penalty+q:Distance2D(desired)*0.65-sep*0.65
        if score<min then best,min=q,score end
    end
    consider(desired)
    local axis=(math.atan2 or math.atan)(a.pos.y-center.y,a.pos.x-center.x)
    local aim=(math.atan2 or math.atan)(desired.y-center.y,desired.x-center.x)
    for _,rad in ipairs({offset,offset*0.89,offset*0.78,r-3}) do
        if gap<=reach+rad then
            local angle=math.pi
            if gap>0.01 and rad>0.01 then
                local cosine=(gap*gap+rad*rad-reach*reach)/(2*gap*rad)
                angle=math.acos(math.max(-1,math.min(1,cosine)))
            end
            local function point(theta)
                consider(center+Vector(math.cos(theta)*rad,math.sin(theta)*rad,0))
            end
            point(aim)
            for i=0,24 do point(axis+angle*(i/12-1)) end
        end
    end
    return best and ground(best)
end
local function coverOriginal(a)
    a.stage="coverOriginal"
    if m.readNumber(m.fieldMode,1,3,1)~=3 or not clone.joined or main.mode~="battle" or clone.mode~="battle"
        or not main.target or main.target~=clone.target or not alive(main.ref) or not alive(clone.ref)
        or not safeTarget(main.target) or reflect(main.target) then return false end
    local other=a==main and clone or main
    if not a.profile.spells(W) or not other.profile.spells(W) then return false end
    if #session.fields==0 and not Combat.executable(a,Combat.ability(a.unit,W)) then return false end
    local route=Engine.duo.route(main)
    if route==false then
        -- A stationary hero already inside a confirmed field can still be
        -- protected while the enemy turns. Never cast into a forced movement.
        local staticPair=false
        if not N.IsRunning(main.ref) and not Combat.inTransit(main,main.target)
            and not N.IsChannellingAbility(main.target) and main.pos:Distance2D(pos(main.target))<=main.range-45 then
            for _,z in ipairs(session.fields) do
                if z.caster==other.ref and not z.pending and z.protect and not z.paired and z.ends>now+0.55
                    and main.pos:Distance2D(z.pos)<z.r then staticPair=true break end
            end
        end
        if staticPair then route=nil
        else
            if a==main or a.pos:Distance2D(main.pos)<260 then a.fieldAttempt=now end
            return false
        end
    end
    local first,waiting,inside=nil,false,0
    for _,z in ipairs(session.fields) do
        local d=z.pos:Distance2D(main.pos)
        if z.protect and z.ends>now then
            if d<z.r then
                a.fieldAttempt=now
                inside=inside+1
                if z.second and z.target==a.target and (z.partner==a.ref or z.partner==other.ref) then
                    waiting=true
                    if z.partner==a.ref and z.caster==other.ref then first=z end
                elseif z.caster==other.ref and not z.pending and not z.paired and not z.mate
                    and not z.retried and z.ends>now+0.5 and (route or main.pos:Distance2D(pos(main.target))<=main.range) then
                    -- A target switch invalidates the old aim, not the field under the hero.
                    first,waiting=z,true
                end
            elseif z.second then
                if d<=z.r+90 and now-z.sent<0.7 then a.fieldAttempt=now else z.second=nil end
            end
        elseif d<z.r and z.ends>now then
            if z.caster==other.ref and not z.pending and not z.paired and
                (not z.target or z.target==a.target) then
                first,waiting=z,true
            else return false end
        end
    end
    if inside>=2 then first=nil end
    if waiting or inside>=2 and (a==main or inField(a.ref)) then a.protectAt=now end
    if not first and route and Engine.duo.windingUp(a,a.target,a.pos:Distance2D(pos(a.target))) then return false end
    if not first then
        if a.fieldAttempt==now then return false end
        if not route and main.pos:Distance2D(pos(main.target))>main.range and not danger(main) then
            if a==clone then a.fieldAttempt=now end
            return false
        end
    end
    local s=spell(a,W)
    if not s then return false end
    local r,duration=fieldSize(s.ref)
    local reach=math.max(0,Combat.range(s)-8)
    local point=math.max(0,Combat.point(s))
    if first then
        if first.pending or now<=first.sent then
            a.fieldAttempt=now
            return false
        end
        if first.ends<=now+point+0.04 then return false end
        local d=main.pos:Distance2D(first.pos)
        if d>=first.r then return false end
        if route then
            local q=Engine.duo.forwardPair(a,other,route,r,reach,first.r,nil,first)
            if q then return sendField(a,s,q,r,duration,point,other,nil,first,true) end
            -- The original forward corridor may no longer fit after a turn.
            if route.walk>0 then return false end
        end
        -- If the chase stopped, complete the pair around the current position.
        local offset=N.IsRunning(main.ref) and math.min(edgeOffset(r),r-22) or edgeOffset(r)
        local axis=d<1 and pos(main.target) or first.pos
        if main.pos:Distance2D(axis)<1 then
            axis=main.pos:Distance2D(a.pos)>1 and a.pos or main.pos+Vector(100,0,0)
        end
        local p=toward(main.pos,axis,-offset) or main.pos
        local enemy=pos(main.threat or main.target)
        if enemy:Distance2D(first.pos)<=first.r and enemy:Distance2D(p)<=r then
            local q=toward(main.pos,enemy,-edgeOffset(r))
            if Combat.fieldPointValid(q,main.pos) and q:Distance2D(enemy)>r and q:Distance2D(a.pos)<=reach
                and q:Distance2D(first.pos)>=math.min(first.r,r)*0.84 then p=q end
        end
        local separated=p:Distance2D(first.pos)>=math.min(first.r,r)*0.82
        local tooClose=enemy:Distance2D(first.pos)<=first.r and enemy:Distance2D(p)<=r
        if not separated or tooClose or a.pos:Distance2D(p)>reach or not Combat.fieldPointValid(p,main.pos) then
            local alternative=Combat.adjustCover(a,first,p,enemy,r,reach)
            if alternative then return sendField(a,s,alternative,r,duration,point,other,nil,first,true) end
            if not separated or a.pos:Distance2D(p)<=reach then return false end
            local walk=(a.pos:Distance2D(p)-reach+60)/speed(a.ref)
            if a==clone and walk<1.4 and first.ends-now>walk+point+delayOut()+0.3
                and (a.ttl<=0 or a.ttl>walk+point+delayOut()) then
                local q=toward(p,a.pos,math.max(0,reach-60))
                if q and (not m.fieldPosition() or a.pos:Distance2D(q)<=m.readNumber(m.fieldStep,60,420,190))
                    and q:Distance2D(pos(a.target))<=math.max(a.range,a.pos:Distance2D(pos(a.target))) then return move(a,q,"К куполу") end
            end
            return false
        end
        return sendField(a,s,p,r,duration,point,other,nil,first,true)
    end
    local ab=partnerField(a,other,true)
    if not ab or inField(main.ref) then
        if a==clone and (N.IsChannellingAbility(main.ref) or main.pos:Distance2D(a.pos)>r+reach or inField(main.ref)) then
            a.fieldAttempt=now
        end
        return false
    end
    local p,q
    if route then
        local mate=Data.init_ability(ab)
        if mate then p,q=Engine.duo.forwardPair(a,other,route,r,reach,fieldSize(ab),math.max(0,Combat.range(mate)-8)) end
        if not p and route.walk<=0 then p,q=coverPoints(a,other,r,reach,ab) end
        if not p then return false end
    else p,q=coverPoints(a,other,r,reach,ab) end
    if not p then
        local gap=main.pos:Distance2D(clone.pos)
        local cloneSpell=a==clone and s or Data.init_ability(ab)
        local maxGap=cloneSpell and Combat.range(cloneSpell)+fieldSize(cloneSpell.ref)-55 or 0
        if gap>maxGap and gap<=maxGap+330 and not danger(main) then
            a.fieldAttempt=now
            if a==clone then
                local q=toward(main.pos,a.pos,math.max(100,maxGap-60))
                if q and (not m.fieldPosition() or a.pos:Distance2D(q)<=m.readNumber(m.fieldStep,60,420,190))
                    and q:Distance2D(pos(a.target))<=math.max(a.range,a.pos:Distance2D(pos(a.target))) then return move(a,q,"К куполу") end
            end
        elseif a==clone then a.fieldAttempt=now end
        return false
    end
    a.fieldAttempt=now
    if not sendField(a,s,p,r,duration,point,other,q,nil,true) then return false end
    a.protectAt=now
    return true
end
function Combat.fieldAgainstRanged(a,other,base,r,reach,shared)
    local enemy=a.threat
    if not enemy or not seen(enemy) or not N.IsRanged(enemy) then enemy=a.target end
    if not enemy or not seen(enemy) or not N.IsRanged(enemy) then return base end
    local target=pos(enemy)
    local distance=base:Distance2D(target)
    if distance>=r+18 then return base end
    local anchor=a.pos
    local step=math.min(r*0.68,math.max(35,r+22-distance))
    local direction=distance>1 and target or anchor+Vector(1,0,0)
    local away=toward(base,direction,-step)
    if not away then return base end
    local dx,dy=away.x-base.x,away.y-base.y
    local best,bestScore=base,math.huge
    local function consider(q)
        if Combat.fieldPointValid(q,anchor) and q:Distance2D(anchor)<=math.min(reach,r*0.93)
            and (not shared or q:Distance2D(other.pos)<=r*0.93) then
            local score=math.max(0,r+18-q:Distance2D(target))*3+q:Distance2D(base)*0.45
            if score<bestScore then best,bestScore=q,score end
        end
    end
    consider(base)
    consider(away)
    consider(toward(base,away,step*0.55))
    consider(ground(away+Vector(-dy*0.58,dx*0.58,0)))
    consider(ground(away+Vector(dy*0.58,-dx*0.58,0)))
    return best
end
local function field(a)
    a.stage="field"
    if a.fieldAttempt==now then return false end
    a.fieldAttempt=now
    local s=spell(a,W)
    if not s then return false end
    local r,duration=fieldSize(s.ref)
    local point=math.max(0,Combat.point(s))
    local reach=math.max(0,Combat.range(s)-8)
    local other=a==clone and main or clone
    local mode=m.readNumber(m.fieldMode,1,3,1)
    local afterCast=now+Combat.castLead(a,s.ref,point,a.pos)+0.06
    if #session.fields==1 then
        local z=session.fields[1]
        if not z.second and z.ends>afterCast and z.pos:Distance2D(a.pos)<=z.r
            and (mode==3 or not N.IsRunning(a.ref)) then return false end
    end
    local route=Engine.duo.route(a)
    if route==false then return false end
    local covered,renew,join,nearest=false,false,nil,nil
    local leaving=false
    local nextPos=route and toward(a.pos,route.aim,math.min(r*0.52,speed(a.ref)*(point+delayOut()+0.28)))
    local gap=alive(other.ref) and other.pos and a.pos:Distance2D(other.pos) or math.huge
    for _,z in ipairs(session.fields) do
        local d=z.pos:Distance2D(a.pos)
        if z.pending and (d<=z.r+12 or nextPos and z.pos:Distance2D(nextPos)<=z.r+12) then return false end
        if z.ends<=afterCast then
            if d<=z.r then
                if z.caster==a.ref and a==main and gap<r*1.7 and partnerField(a,other) then return false end
                renew=true
            end
        else
            if d<=z.r then
                if nextPos and mode~=3 and N.IsRunning(a.ref) and d>z.r*0.60
                    and nextPos:Distance2D(z.pos)>z.r+6 then leaving=true
                else covered=true end
            end
            if not nearest or d<nearest.pos:Distance2D(a.pos) then nearest=z end
            if not route and not z.protect and z.second and z.partner==a.ref and z.caster==other.ref and z.target==a.target
                and other.target==a.target and not z.pending and now>z.sent
                and wantPair(a,mode,gap,math.min(z.r,r)) and z.second:Distance2D(a.pos)<=math.min(reach,r*0.9)
                and z.pos:Distance2D(other.pos)<=z.r and z.pos:Distance2D(z.second)<z.r+r-30 then
                join=z
            end
        end
    end
    if not join and (covered or inField(a.ref) and not renew and not leaving) then return false end
    if nearest and nearest.sent==now and nearest.pos:Distance2D(a.pos)<nearest.r+2*r then return false end
    if nearest and mode==2 and not leaving and gap<r*3.1 and nearest.pos:Distance2D(other.pos)<=nearest.r then return false end
    local p,second
    if route then
        p=Engine.duo.forwardField(a,other,route,r,reach,gap<=r*1.7 and mode~=3)
        if not p then return false end
    elseif join then
        p=join.second
    elseif nearest and nearest.pos:Distance2D(a.pos)<nearest.r+r*1.7 then
        local d=nearest.pos:Distance2D(a.pos)
        local overlap=math.min(r,nearest.r)*0.55
        local shift=math.max(-r*0.85,math.min(r*0.65,nearest.r+r-overlap-d))
        local delta=math.max(-reach,math.min(reach,shift))
        p=toward(a.pos,nearest.pos,-delta)
    else
        if mode==1 and not renew and gap<=3.1*r then p,second=jointField(a,other,r,reach,mode) end
        if not p then
            local shared=gap<=1.7*r and gap<=2*reach and not (mode==3 and clone.joined)
            p=shared and toward(a.pos,other.pos,gap*0.5) or a.pos
            p=Combat.fieldAgainstRanged(a,other,p,r,reach,shared)
        end
    end
    if not Combat.fieldPointValid(p,a.pos) then
        if join or route or not Combat.fieldPointValid(a.pos,a.pos) then return false end
        p,second=a.pos,nil
    end
    for _,z in ipairs(session.fields) do
        local sameArea=z.pos:Distance2D(p)<math.min(z.r,r)*0.95
        if sameArea and (z.pending or z.ends>now+Combat.castLead(a,s.ref,point,p)+0.06) then return false end
    end
    return sendField(a,s,p,r,duration,point,other,second,join)
end
local function armTime(ab)
    local t=special(ab,"base_activation_delay")
    if t<=0 then t=special(ab,"activation_delay") end
    return t>0 and t<=5 and t or 1.5
end
local function walkableLead(p,q,d)
    if d<1 then return p end
    local last=p
    local steps=math.min(40,math.ceil(d/50))
    for i=1,steps do
        local v=toward(p,q,d*i/steps)
        if (GridNav and GridNav.IsTraversable and GridNav.IsTraversable(v)==false) or not clear(last,v) then break end
        last=v
    end
    return last
end
function Combat.sample(sample,u)
    if not u or not N.IsRunning(u) or N.IsChannellingAbility(u) then return end
    local p=pos(u)
    if not sample or sample.u~=u or now-sample.at>0.32 then
        return {u=u,at=now,x=p.x,y=p.y,confidence=0}
    end
    local dt=now-sample.at
    local dx,dy=p.x-sample.x,p.y-sample.y
    local minSample=session.rage and dx*dx+dy*dy>=16 and 0.031 or 0.046
    if dt<minSample then return sample end
    local vx,vy=dx/dt,dy/dt
    local rate=math.sqrt(vx*vx+vy*vy)
    local limit=speed(u)
    sample.x,sample.y,sample.at=p.x,p.y,now
    if rate<35 or rate>limit*1.35 then
        sample.vx,sample.vy,sample.ax,sample.ay,sample.confidence=nil,nil,nil,nil,0
        if rate>limit*1.35 then sample.turnUntil=now+0.16 end
        return sample
    end
    local k=math.min(1,limit/rate)
    vx,vy=vx*k,vy*k
    local oldx,oldy=sample.vx,sample.vy
    local confidence=sample.confidence or 0
    local model=m.readNumber(m.predictModel,1,3,1)
    if oldx and oldy then
        local oldRate=math.sqrt(oldx*oldx+oldy*oldy)
        local dot=(vx*oldx+vy*oldy)/math.max(1,rate*k*oldRate)
        if dot<0.68 then
            sample.turnUntil=now+(model==3 and 0.21 or 0.14)
            sample.ax,sample.ay,confidence=0,0,0.22
        elseif model~=2 then
            local mix=math.min(0.94,math.max(0.65,dt*10))
            if dot<0.92 then mix=0.92 end
            vx,vy=oldx+(vx-oldx)*mix,oldy+(vy-oldy)*mix
            -- dt is already bounded by minSample above.
            do
                local ax,ay=(vx-oldx)/dt,(vy-oldy)/dt
                local accel=math.sqrt(ax*ax+ay*ay)
                local cap=math.max(80,limit*1.25)
                local f=math.min(1,cap/math.max(1,accel))
                sample.ax=(sample.ax or 0)*0.46+ax*f*0.54
                sample.ay=(sample.ay or 0)*0.46+ay*f*0.54
            end
            confidence=math.min(1,confidence+0.22)
        else sample.ax,sample.ay,confidence=0,0,math.min(1,confidence+0.3) end
    else sample.ax,sample.ay,confidence=0,0,0.48 end
    sample.vx,sample.vy,sample.confidence=vx,vy,confidence
    return sample
end
function Combat.watchEscape(a,u)
    if not u or not seen(u) then a.watch=nil return end
    local v=a.watch
    local p=pos(u)
    if not v or v.u~=u or now-v.at>0.32 then
        a.watch={u=u,x=p.x,y=p.y,at=now}
        return
    end
    local dt=now-v.at
    local dx,dy=p.x-v.x,p.y-v.y
    local jump=dx*dx+dy*dy
    if dt<0.043 and jump<75*75 then return end
    local limit=math.max(49,dt*speed(u)*1.58+12)
    if jump>limit*limit then
        v.unstable=now+0.14
        a.motion=nil
        if a.tracks then a.tracks[u]=nil end
    end
    v.x,v.y,v.at=p.x,p.y,now
end
function Combat.observe(a,u)
    Combat.watchEscape(a,u)
    a.motion=a.tracks and a.tracks[u] or Combat.sample(a.motion,u)
end
function Combat.predict(a,u,t,cast)
    local p=pos(u)
    if type(t)~="number" or t<=0 or t~=t or not N.IsRunning(u) or N.IsChannellingAbility(u) then return p,1 end
    t=math.min(3.5,t)
    if a.watch and a.watch.u==u and a.watch.unstable and now<a.watch.unstable then return p,0 end
    local model=m.readNumber(m.predictModel,1,3,1)
    local sample=a.motion and a.motion.u==u and a.motion or a.tracks and a.tracks[u]
    local maxDist=speed(u)*t
    if sample and sample.vx and now-sample.at<0.17 then
        local confidence=sample.confidence or 0.5
        local turning=sample.turnUntil and now<sample.turnUntil
        local h=t
        if turning and model~=2 then h=t*(model==3 and 0.52 or 0.76)
        elseif model==3 then h=t*(0.66+0.34*confidence) end
        local dx,dy=sample.vx*h,sample.vy*h
        if model==1 and not turning and confidence>=0.65 then
            local k=0.5*math.min(0.46,h)^2*confidence
            dx,dy=dx+(sample.ax or 0)*k,dy+(sample.ay or 0)*k
        end
        local dist=math.sqrt(dx*dx+dy*dy)
        local f=math.min(1,maxDist/math.max(1,dist))
        return Vector(p.x+dx*f,p.y+dy*f,p.z),turning and 0.28 or confidence
    end
    if rules.predict_pos then
        local q=rules.predict_pos(a.ref,u,t,tonumber(cast) or 0)
        if q and type(q.x)=="number" and type(q.y)=="number" and q.x==q.x and q.y==q.y then
            local dx,dy=q.x-p.x,q.y-p.y
            local length=math.sqrt(dx*dx+dy*dy)
            if length<math.huge then
                local cap=maxDist*(model==3 and 0.83 or 1)
                local k=math.min(1,cap/math.max(1,length))
                return Vector(p.x+dx*k,p.y+dy*k,p.z),0.40
            end
        end
    end
    local rot=E.GetRotation and E.GetRotation(u)
    local dir=rot and rot:GetForward()
    if dir and type(dir.x)=="number" and type(dir.y)=="number" then
        local length=math.sqrt(dir.x^2+dir.y^2)
        if length>0.01 and length<math.huge then return p+Vector(dir.x/length,dir.y/length,0)*(maxDist*0.65),0.24 end
    end
    return p,0
end
function Combat.intercept(a,u,base)
    local p=pos(u)
    if not m.predictMove() or not N.IsRunning(u) or N.IsChannellingAbility(u) then return p end
    local turn=Combat.faceTime(a,p)
    local horizon=math.min(0.7,base+delayOut()+math.min(0.2,turn))-Combat.heldTime(u)
    if horizon<=0 then return p end
    if a.motion and a.motion.u==u and a.motion.turnUntil and now<a.motion.turnUntil then horizon=horizon*0.3 end
    local q=Combat.predict(a,u,horizon,0)
    if not q then return p end
    local length=math.min(300,speed(u)*horizon,q:Distance2D(p))
    return walkableLead(p,q,length)
end
function Engine.duo.reserveTrap(a,u,p,r,timed)
    if timed or not m.reserveSpark() or not a.partner or a.partner.target~=u or N.IsChannellingAbility(u) then return false end
    local last=session.trap
    if not last or last.u~=u or last.source~=a.partner.ref then return false end
    local left=last.untilTime-now
    if left<=0 or left>m.readNumber(m.reserveWindow,100,1500,650)*0.001 then return false end
    return last.p:Distance2D(p)<=r*0.52 and last.p:Distance2D(pos(u))<=r*0.65
end
function Engine.duo.sparkReach(a,u,reach,radius,timed)
    local edgeCast=m.reachSpark() and not timed and N.IsRunning(u) and not N.IsChannellingAbility(u)
        and m.readNumber(m.sparkLead,0,100,65)>0 and Combat.heldTime(u)<0.12 and not Combat.inTransit(a,u)
    return reach+radius*(edgeCast and 0.75 or 0.45)
end
function Engine.duo.spark(a,u,timed)
    a.stage="Engine.duo.spark"
    local s=spell(a,F)
    if not s then return false end
    if N.IsMagicImmune and N.IsMagicImmune(u) and not timed then return false end
    if (timed or m.readNumber(m.sparkLead,0,100,65)>0) and Combat.inTransit(a,u) then return false end
    local p=pos(u)
    local actual=p
    local confidence,horizon=1,0
    local delay=armTime(s.ref)+Combat.castLead(a,s.ref,Combat.point(s),p)
    local radius=Combat.sparkRadius(s.ref)
    if N.IsRunning(u) and not N.IsChannellingAbility(u) then
        local ahead=math.min(3.5,math.max(0,delay-Combat.heldTime(u)))*m.readNumber(m.sparkLead,0,100,65)/100
        local motion=a.motion
        if motion and motion.u==u and motion.turnUntil and motion.turnUntil>now then
            ahead=ahead*math.max(0.25,1-5*(motion.turnUntil-now))
        end
        if ahead>0 then
            local predicted,quality=Combat.predict(a,u,ahead,s.cast_time_timer and s:cast_time_timer() or 0)
            if predicted then
                confidence,horizon=quality or 0.4,ahead
                local lead=math.min(predicted:Distance2D(p),speed(u)*ahead)
                p=walkableLead(p,predicted,lead)
            end
        end
    end
    local forecast=p
    local reach=math.max(0,Combat.range(s)-8)
    if reach<1 then return false end
    local limit=Engine.duo.sparkReach(a,u,reach,radius,timed)
    local function feasible(q)
        local d=a.pos:Distance2D(q)
        if d>limit then return end
        if d>reach then
            local edge=toward(a.pos,q,reach)
            if not clear(q,edge) then return end
            return edge
        end
        return q
    end
    local best=feasible(forecast)
    if not timed and m.sparkCoverage() and horizon>0.08 and actual:Distance2D(forecast)>55 then
        local distance=actual:Distance2D(forecast)
        local uncertainty=math.min(radius*0.72,distance*(0.20+0.36*(1-confidence)))
        local earlier=toward(forecast,actual,math.min(distance,uncertainty))
        local later=toward(actual,forecast,distance+math.min(radius*0.35,uncertainty*0.5))
        local function score(q)
            if not q then return -math.huge end
            local function coverage(v) return math.max(0,1-q:Distance2D(v)/radius) end
            return coverage(forecast)*3+coverage(earlier)*(1.6-confidence*0.6)+coverage(later)*confidence*0.46
        end
        local value=score(best)
        for _,q in ipairs({earlier,later,toward(forecast,actual,uncertainty*0.5)}) do
            local candidate=feasible(q)
            if candidate and candidate:Distance2D(forecast)<radius and clear(forecast,candidate) then
                local v=score(candidate)
                if v>value+0.01 then best,value=candidate,v end
            end
        end
    end
    local trap=Engine.duo.trap(a,u,forecast,radius)
    if trap~=forecast then
        local candidate=feasible(trap)
        if candidate and candidate:Distance2D(forecast)<=radius*1.05
            and (not best or not session.trap or candidate:Distance2D(session.trap.p)>best:Distance2D(session.trap.p)+10) then best=candidate end
    end
    p=best
    if not p or Engine.duo.reserveTrap(a,u,p,radius,timed) then return false end
    if a.sparkTick==session.frameTick and a.sparkTarget==u then return false end
    a.sparkTick,a.sparkTarget=session.frameTick,u
    if castAt(a,s,p,"Спарк") then
        session.trap={u=u,source=a.ref,p=p,untilTime=now+delay}
        a.pending.trap=session.trap
        return true
    end
    return false
end
function Engine.duo.flux(a,u)
    a.stage="Engine.duo.flux"
    if a.fluxTick==session.frameTick and a.fluxTarget==u then return false end
    a.fluxTick,a.fluxTarget=session.frameTick,u
    if a.defense and a.defense.probeUntil and now<a.defense.probeUntil then return false end
    local s=spell(a,Q)
    if not s or a.pos:Distance2D(pos(u))>Combat.range(s) then return false end
    if protected(u) or has(u,"modifier_slark_dark_pact_pulses") then return false end
    local valid
    if type(rules.target_check)=="function" then valid=rules.target_check(Q) end
    if valid==false or valid==nil and not Combat.availableEnemy(u) then return false end
    return Combat.castSpell(a,s,nil,u,"Поток")
end
-- Primary control has already been offered. A denied or unavailable spell never holds the actor.
function Engine.duo.sequence(a,u,d)
    if not m.sequence() or (a.mode~="battle" and a.mode~="escort") or Combat.helping(a)
        or protected(u) or reflect(u) or Combat.waitInvis(a) or volley(a)
        or not Combat.availableEnemy(u) or (focus:invul_duration(true) or 0)>0 then return false end
    local sel=a.profile.spells
    local q=sel(Q) and Combat.executable(a,Combat.ability(a.unit,Q))
    local f=sel(F) and Combat.executable(a,Combat.ability(a.unit,F))
    if not Combat.canOpen(a,d) then return false end
    if sel(W) and not (a.partner and a.partner.pending and a.partner.pending.landing) then
        if m.readNumber(m.fieldMode,1,3,1)==3 and coverOriginal(a) then return true end
        if d<=a.range+145 and not Engine.duo.windingUp(a,u,d) then
            if Engine.duo.earlyField(a) or d<=a.range and field(a) then return true end
        end
    end
    if session.rage and d>a.range+75 and not Engine.duo.windingUp(a,u,d)
        and a.profile.chase() and not (a.profile.blink() and FogOfWar and FogOfWar.IsPointVisible and Combat.blinkItem(a))
        and Engine.duo.chasePike(a,u,d) then return true end
    if not (q or f) then return false end
    local p=a.partner and a.partner.pending
    local parallel=f and session.rage and m.parallel() and m.adaptive() and p and p.target==u
        and not p.link and now<p.untilTime and validRef(p.ref) and itemName(p.ref)==Q
    if parallel and Engine.duo.spark(a,u) then return true end
    if q and Engine.duo.flux(a,u) then return true end
    if f and not parallel and not Engine.duo.windingUp(a,u,d) then
        -- Preserve the approach when a blink will put the target in control range.
        if d>a.range+220 and a.profile.blink() and FogOfWar and FogOfWar.IsPointVisible then
            local ab,_,reach=Combat.blinkItem(a)
            if ab and d<=reach+a.range-8 then return false end
        end
        return Engine.duo.spark(a,u)
    end
    return false
end
function Engine.duo.fluxETA(a,u)
    if not a or a.target~=u or a.mode~="battle" or a.longChase or a.pending or a.teleport
        or Combat.helping(a) or not a.profile.spells(Q) or not alive(a.ref) or N.IsChannellingAbility(a.ref)
        or Combat.waitInvis(a) or not rules.can_combo(a.unit) or volley(a) then return math.huge end
    local s=spell(a,Q)
    local p=pos(u)
    if not s or a.pos:Distance2D(p)>Combat.range(s) then return math.huge end
    return Combat.point(s)+Combat.faceTime(a,p)
end
function Engine.duo.approach(a,u)
    a.stage="Engine.duo.approach"
    local p=pos(u)
    local d=a.pos:Distance2D(p)
    if N.IsRunning(u) then
        local horizon=math.min(0.42,math.max(0,d-a.range)/speed(a.ref))
        if a.motion and a.motion.turnUntil and now<a.motion.turnUntil then horizon=horizon*0.25 end
        local future=Combat.predict(a,u,horizon,0)
        if future and future:Distance2D(p)<340 and clear(p,future) then p=future end
    end
    local reach=math.max(100,a.range*0.87)
    local step=math.max(75,a.pos:Distance2D(p)-reach)
    local label=d>1650 and "Сближение" or "Погоня"
    local goal=toward(a.pos,p,step)
    if a==clone and a.partner==main and d<1350 and goal:Distance2D(main.pos)<245 then
        local dx,dy=goal.x-p.x,goal.y-p.y
        local len=math.max(1,math.sqrt(dx*dx+dy*dy))
        local left=ground(goal+Vector(-dy*185/len,dx*185/len,0))
        local right=ground(goal+Vector(dy*185/len,-dx*185/len,0))
        if not a.flank then a.flank=left:Distance2D(main.pos)>right:Distance2D(main.pos) and 1 or -1 end
        local alternative=a.flank==1 and left or right
        local dive=Combat.towerDive(a,u)
        if alternative:Distance2D(p)<=a.range and safeStep(a,alternative,dive) and clear(a.pos,alternative)
            and (dive or not unsafe(a,alternative)) then goal=alternative end
    end
    return move(a,goal,label)
end
function Engine.duo.windingUp(a,u,d)
    local last=a.orders
    if last.kind~="attack" or last.target~=u or last.released or d>a.range+115 then return false end
    local point=N.GetAttackAnimationTime and N.GetAttackAnimationTime(a.ref) or 0.3
    local age=now-last.at
    if age>=0.08 and N.GetAttackTarget then
        local current=N.GetAttackTarget(a.ref)
        if current and current~=u then return false end
    end
    return age<math.min(0.55,point+0.08) and (age<0.1 or N.IsAttacking(a.ref))
end
function Engine.duo.fieldStep(a,u)
    if a.fieldStepFrame==session.frameTick then return false end
    if not m.fieldPosition() or (a.mode~="battle" and a.mode~="escort") or not safeTarget(u)
        or Combat.helping(a) or Combat.waitInvis(a) or a.pending or a.teleport or volley(a)
        or a==main and session.force or not rules.can_combo(a.unit) or Combat.state(a.ref,"MODIFIER_STATE_ROOTED")
        or Combat.state(a.ref,"MODIFIER_STATE_STUNNED") or N.IsChannellingAbility(a.ref)
        or reflect(u) or Combat.barrier(u)=="aeon" then return false end
    local p=pos(u)
    local d=a.pos:Distance2D(p)
    local cap=m.readNumber(m.fieldStep,60,420,190)
    if d>a.range+cap or Engine.duo.windingUp(a,u,d)
        or d<=a.range and Combat.health(u)<=damage(a,u) and Combat.canAttack(a.ref,u) then return false end
    if a.fieldRetry and now<a.fieldRetry then return false end
    a.fieldStepFrame=session.frameTick
    local seek=a.fieldSeek
    if seek and seek.target~=u then seek=nil a.fieldSeek=nil end
    if seek then
        local progressed=a.pos:Distance2D(seek.last)
        seek.traveled=seek.traveled+progressed
        seek.last=Combat.snapshot(a.pos)
        if progressed>=4 then seek.progressAt=now end
        if now>seek.deadline or seek.traveled>cap+12 or now-seek.progressAt>0.34 then
            a.fieldSeek,a.fieldRetry=nil,now+0.42
            return false
        end
    end
    local zones={}
    local function coverage(q,t)
        local count=0
        for _,z in ipairs(zones) do
            if z.ends>now+t and q:Distance2D(z.pos)<=z.r-7 then count=count+1 end
        end
        return count
    end
    for _,z in ipairs(session.fields) do
        if not z.pending and z.r>25 and z.ends>now+0.35 and a.pos:Distance2D(z.pos)<=z.r+cap then
            zones[#zones+1]=z
        end
    end
    local inside=coverage(a.pos,0.35)
    local overlap=m.readNumber(m.fieldMode,1,3,1)==3 and (a~=main or m.recenter())
    if inside>0 and (inside>=2 or not overlap) then a.fieldSeek=nil return false end
    if #zones==0 then a.fieldSeek=nil return false end
    -- Trust confirmed geometry over a lingering aura; do not walk toward a pending cast.
    local limit=inside>0 and math.min(cap,90) or cap
    local budget=math.max(0,limit-(seek and seek.traveled or 0))
    if budget<8 then a.fieldSeek=nil return false end
    local best,min=nil,math.huge
    local dive=Combat.towerDive(a,u)
    local function consider(q,z,radius)
        if not Combat.fieldPointValid(q,a.pos) or z.pos:Distance2D(q)>radius+0.1 then return end
        local step=a.pos:Distance2D(q)
        if step<8 or step>budget or q:Distance2D(p)>a.range then return end
        if hp(a.ref)<41 and d<330 and q:Distance2D(p)<d-20 then return end
        local eta=step/math.max(1,speed(a.ref))+delayOut()
        if z.ends<=now+eta+0.50 or a.ttl>0 and a.ttl<=eta+0.45 then return end
        local count=coverage(q,eta+0.45)
        if count<=inside then return end
        -- A short overlap correction must fit between attacks.
        if inside>0 and a.nextAttack and a.nextAttack>now and eta>a.nextAttack-now+0.04 then return end
        local future=N.IsRunning(u) and Combat.predict(a,u,math.min(0.60,eta+0.15),0) or p
        if not future or q:Distance2D(future)>a.range+3 then return end
        if not clear(a.pos,q) or not safeStep(a,q,dive) or not Combat.pushPath(a.pos,q)
            or math.abs(a.pos.z-q.z)>120 then return end
        if not dive then
            for _,t in ipairs(a.towers) do
                if alive(t) then
                    local tp=pos(t)
                    local r=math.max(825,(rules.get_attack_range and rules.get_attack_range(t) or 0)+65)
                    local after=q:Distance2D(tp)
                    if after<r and after<=a.pos:Distance2D(tp) then return end
                end
            end
        end
        -- Walking a few units sideways does not need the same clearance as a blind Blink.
        for _,v in ipairs(a.enemies) do
            if v~=u and alive(v) then
                local vp=pos(v)
                local new=q:Distance2D(vp)
                if new<230 and new+45<a.pos:Distance2D(vp) then return end
            end
        end
        local rank=step*1.25+math.max(0,q:Distance2D(future)-a.range*0.75)*0.4
            -(z.pos:Distance2D(p)>z.r and 30 or 0)-(count-inside-1)*38
        if seek and seek.zone==z then rank=rank-14 end
        if rank<min then min,best=rank,{point=q,zone=z,eta=eta} end
    end
    for _,z in ipairs(zones) do
        local v=z.pos:Distance2D(a.pos)
        for _,inset in ipairs({math.min(24,z.r*0.12),12}) do
            local radius=z.r-inset
            if radius>15 and v-radius<=budget then
                consider(toward(z.pos,a.pos,math.min(radius,v)),z,radius)
                consider(toward(z.pos,p,math.min(radius,z.pos:Distance2D(p))),z,radius)
                if z.anchor then consider(z.anchor,z,radius) end
                if v>1 then
                    local dx,dy=(a.pos.x-z.pos.x)/v,(a.pos.y-z.pos.y)/v
                    for _,angle in ipairs({-0.35,0.35,-0.65,0.65}) do
                        consider(ground(z.pos+Vector((dx*math.cos(angle)-dy*math.sin(angle))*radius,
                            (dx*math.sin(angle)+dy*math.cos(angle))*radius,0)),z,radius)
                    end
                end
            end
            -- The nearest valid interior position is good enough in this frame.
            if best and inside==0 and best.eta<0.24 then break end
        end
    end
    if not best then
        if seek then a.fieldRetry=now+0.25 end
        a.fieldSeek=nil
        return false
    end
    if not seek then
        seek={target=u,last=Combat.snapshot(a.pos),traveled=0,progressAt=now,
            deadline=now+math.min(1.05,limit/math.max(1,speed(a.ref))+delayOut()+0.22)}
        a.fieldSeek=seek
    end
    seek.zone=best.zone
    if move(a,best.point,"В купол","field") then return true end
    a.fieldSeek,a.fieldRetry=nil,now+0.28
    return false
end
function Combat.stayField(a,u,q)
    if not m.fieldPosition() or not q then return false end
    local p=pos(u)
    if a.pos:Distance2D(p)>a.range-15 then return false end
    local current=0
    local after=0
    for _,z in ipairs(session.fields) do
        if not z.pending and z.ends>now+0.65 then
            if a.pos:Distance2D(z.pos)<=z.r-6 then current=current+1 end
            if q:Distance2D(z.pos)<=z.r-10 then after=after+1 end
        end
    end
    if current<=after then return false end
    local future=N.IsRunning(u) and Combat.predict(a,u,0.35,0) or p
    return future and a.pos:Distance2D(future)<=a.range-10 or false
end
function Engine.duo.strike(a,u)
    a.stage="Engine.duo.strike"
    local d=a.pos:Distance2D(pos(u))
    if Engine.duo.windingUp(a,u,d) then a.action="Атака" return true end
    if Engine.duo.fieldStep(a,u) then return true end
    if not m.fieldPosition() and m.readNumber(m.fieldMode,1,3,1)==3 and Combat.recenter(a) then return true end
    if d>a.range then
        local moved=Engine.duo.approach(a,u)
        if a==clone and a.shot==u and now<(a.nextAttack or now) and a.orders.kind=="move" then
            a.stepShot=a.nextAttack
        end
        return moved
    end
    a.disengage=nil
    if not Combat.canAttack(a.ref,u) then
        if Combat.attackable(a.ref,u) and d>a.range*0.94 then return Engine.duo.approach(a,u) end
        return stop(a,"Нет атаки")
    end
    if a==clone and m.kite() and a.shot==u and now<(a.nextAttack or now) then
        if a.stepShot==a.nextAttack and a.orders.kind=="move" then
            local q=a.orders.point
            local p=pos(u)
            local towardEnemy=(q.x-a.pos.x)*(p.x-a.pos.x)+(q.y-a.pos.y)*(p.y-a.pos.y)
            if not Combat.stayField(a,u,q) and (a.orders.label=="Кайт" or towardEnemy>0 and d>0.63*a.range) then
                a.action=a.orders.label
                return true
            end
            return attack(a,u,"Атака")
        end
        local window=math.min(0.48,a.nextAttack-now)
        local p=pos(u)
        local future=N.IsRunning(u) and Combat.predict(a,u,window,0) or nil
        local ahead=future and a.pos:Distance2D(future) or d
        local fleeing=ahead>d+30
        local step,label
        if d<a.range*0.65 and not fleeing and (not a.boostUntil or now>a.boostUntil) then
            step=math.min(a.range*0.83-d,(a.nextAttack-now)*speed(a.ref),a.range*0.88-ahead)
            label="Кайт"
        elseif fleeing and ahead>a.range and d>a.range*0.76 then
            step=math.min(speed(a.ref)*window,d-a.range*0.72)
            label="Погоня"
        end
        if step and step>55 then
            local q=label=="Кайт" and toward(a.pos,p,-step) or toward(a.pos,future,step)
            if not Combat.stayField(a,u,q) and landing(a,q,u) and clear(a.pos,q) and move(a,q,label) then
                a.stepShot=a.nextAttack
                return true
            end
        end
    end
    return attack(a,u,"Атака")
end
local function dagon(a)
    local ab=ready(a,"item_dagon") or ready(a,"item_dagon_upgraded")
    if ab then return ab end
    for level=5,2,-1 do
        ab=ready(a,"item_dagon_"..level)
        if ab then return ab end
    end
end
Combat.linkItems={
    item_diffusal_blade={cost=0.08},
    item_disperser={cost=0.14},
    item_rod_of_atos={cost=0.11,projectile=1500},
    item_orchid={cost=0.27},
    item_nullifier={cost=0.33,projectile=1100}
}
function Combat.linkPlan(a,u)
    if not alive(a.ref) or not seen(u) or a.target~=u or a.teleport or a.volley
        or Combat.helping(a) or a==main and session.yieldMain or a==clone and session.manual
        or N.IsChannellingAbility(a.ref) or Combat.waitInvis(a)
        or a.pending and now<a.pending.untilTime and not a.pending.applied
            and validRef(a.pending.ref) and (A.GetCooldown(a.pending.ref) or 0)<=0 then return end
    if Combat.barrier(u) or has(u,"modifier_invulnerable") or reflect(u) then return end
    local d=a.pos:Distance2D(pos(u))
    if d<=a.range and Combat.health(u)<=damage(a,u) and Combat.canAttack(a.ref,u) then return end
    local best,min
    for _,id in ipairs(Combat.ids(a.profile.items.linkbreaker_items())) do
        local ab,s,flight,cost
        if id==Q and a.profile.spells(Q) then
            s=spell(a,Q)
            if s and d<=Combat.range(s) then ab=s.ref cost=0 end
        elseif m.linkFallback() and Combat.linkItems[id] and Combat.selectedItem(a,id) then
            local spec=Combat.linkItems[id]
            local item=ready(a,id)
            if item and d<=Combat.itemReach(a,item) then ab=item cost=spec.cost flight=spec.projectile end
        end
        if ab then
            local projectile=special(ab,"projectile_speed")
            if projectile>100 then flight=projectile end
            local travel=flight and d/flight or 0
            local delay=Combat.castWindow(a,ab,s and Combat.point(s) or nil,pos(u))
            local score=delay+travel+cost
            if (not min or score<min) and (a.ttl<=0 or delay+travel+0.12<a.ttl) then
                best={ab=ab,spell=s,id=id,score=score,delay=delay,flight=travel}
                min=score
            end
        end
    end
    return best
end
function Combat.breakLink(a,u)
    if not m.link() or not N.IsLinkensProtected or not N.IsLinkensProtected(u) then
        session.links[u]=nil
        return false
    end
    if (session.links[u] or -math.huge)>now then return false end
    local plan=Combat.linkPlan(a,u)
    if not plan then return false end
    local ok
    if plan.spell then ok=Combat.castSpell(a,plan.spell,nil,u,"Сбить Linken’s")
    else ok=use(a,plan.ab,u,"Сбить Linken’s") end
    if not ok then return false end
    local deadline=now+math.max(plan.delay,a.pending.untilTime-now)
    a.pending.untilTime=deadline
    a.pending.target,a.pending.link=u,deadline+plan.flight+0.10
    session.links[u]=a.pending.link
    return true
end
function Combat.blinkItem(a)
    for name,base in pairs(Combat.blinks) do
        local ab=ready(a,name)
        if ab and (A.GetCooldown(ab) or 0)<=0 then
            local limit=special(ab,"blink_range")
            if limit<900 then limit=A.GetCastRange(ab) or 0 end
            if limit<900 or limit>2200 then limit=base end
            return ab,name,limit-18
        end
    end
end
function Engine.duo.reach(a)
    if not a.reach then return a==clone and attackReach(a) or math.huge end
    if a~=clone or a.reach>=2000 or a.ttl<0.82 or not a.profile.blink()
        or not FogOfWar or not FogOfWar.IsPointVisible or a.teleport or Combat.helping(a)
        or a.boostUntil and now<a.boostUntil then return a.reach end
    if a.reachAt==session.frameTick then return a.fightRange end
    local ab,_,limit=Combat.blinkItem(a)
    a.reachAt=session.frameTick
    a.fightRange=ab and math.max(a.reach,limit+a.range-35) or a.reach
    return a.fightRange
end
function Combat.safeBlink(a,q,limit,enemies,u,margin)
    if not q or a.pos:Distance2D(q)>limit or not FogOfWar or not FogOfWar.IsPointVisible
        or not FogOfWar.IsPointVisible(Vector(q.x,q.y,q.z+24)) then return false end
    if GridNav and GridNav.IsTraversable then
        if not GridNav.IsTraversable(q) then return false end
    elseif not clear(a.pos,q) then return false end
    if session.jump and session.jump.owner~=a.ref and now-session.jump.at<0.35 and q:Distance2D(session.jump.p)<160 then return false end
    for _,v in ipairs(enemies) do
        if v~=u and q:Distance2D(pos(v))<margin then return false end
    end
    if Combat.towerDive(a,u) then return Combat.pushPath(a.pos,q) end
    return not unsafe(a,q) and #(Towers.InRadius(q,920,hero.team,FOE) or {})==0
end
function Combat.castBlink(a,q,ab,id,u)
    local cast
    if A.CastPosition and not (a.failedItem==ab and now-a.failedAt<1 and a.failCount%2==1) then
        local result=A.CastPosition(ab,q,false,false,false,SCRIPT_ID,false)
        cast=result~=false
    end
    if not cast and O.DOTA_UNIT_ORDER_CAST_POSITION then cast=order(a,O.DOTA_UNIT_ORDER_CAST_POSITION,nil,q,ab) end
    if not cast then Combat.retryItem(a,ab) return false end
    if Data.mark_cast_in_flight then Data.mark_cast_in_flight(ab) end
    acknowledge(a,ab,"Блинк")
    a.pending.item,a.pending.origin=id,Vector(a.pos.x,a.pos.y,a.pos.z)
    a.pending.untilTime=now+math.min(0.55,0.17+2*delayOut())
    a.pending.landing=q
    if not u then a.refresh,a.localScan,a.route,a.waveSample=nil,nil,nil,nil end
    if u then a.landedFor,a.landUntil=u,now+0.85 end
    session.jump={at=now,p=q,owner=a.ref}
    return true
end
function Combat.fieldScore(q,enemy,delay)
    local value=0
    for _,z in ipairs(session.fields) do
        if z.ends>now+delay+0.4 and (not z.pending or z.start<=now+delay) then
            local depth=z.r-q:Distance2D(z.pos)
            if depth>=2 then
                local bonus=enemy:Distance2D(z.pos)>z.r and 430 or 180
                value=value+(bonus+math.min(80,depth))*(z.pending and 0.6 or 1)
            end
        end
    end
    return value
end
function Combat.pikeAim(a,u,p,future,d,length,dir)
    local best,min=nil,math.huge
    local dive=Combat.towerDive(a,u)
    local function consider(goal,turn)
        if turn and (not m.predictMove() or a.pos:Distance2D(goal)<1) then return end
        local q=turn and toward(a.pos,goal,length) or goal
        if not q then return end
        local gap=q:Distance2D(future)
        if q:Distance2D(p)<205 or gap>a.range-12 or gap<215 or gap>d-240 then return end
        local score=gap+(turn and (session.rage and 135 or 85) or 0)-Combat.fieldScore(q,future,0.4)
        if score>=min or not Combat.pushPath(a.pos,q) or not clear(a.pos,q) or not landing(a,q,u,dive)
            or GridNav and GridNav.IsTraversable and not GridNav.IsTraversable(q) then return end
        for _,v in ipairs(a.enemies) do if v~=u and q:Distance2D(pos(v))<650 then return end end
        if FogOfWar and FogOfWar.IsPointVisible and not FogOfWar.IsPointVisible(Vector(q.x,q.y,q.z+24)) then return end
        if not dive and #(Towers.InRadius(q,900,hero.team,FOE) or {})>0 then return end
        best,min={point=q,turn=turn},score
    end
    local path=a.pos:Distance2D(future)
    if path<1 then return end
    local alignment=(dir.x*(future.x-a.pos.x)+dir.y*(future.y-a.pos.y))/path
    if alignment>0.15 then
        consider(ground(a.pos+dir*length),false)
        if best and session.rage and Combat.fieldScore(best.point,future,0.4)>0 then return best end
    end
    consider(future,true)
    for _,z in ipairs(session.fields) do
        if z.ends>now+0.8 and math.abs(a.pos:Distance2D(z.pos)-length)<z.r then consider(z.pos,true) end
    end
    return best
end
function Combat.jump(a,p,u)
    a.stage="Combat.jump"
    if not FogOfWar or not FogOfWar.IsPointVisible or not (A.CastPosition or O.DOTA_UNIT_ORDER_CAST_POSITION)
        or a.teleport or volley(a) or Combat.helping(a) or a==main and session.force
        or a.ttl>0 and a.ttl<0.7 then return false end
    local d=a.pos:Distance2D(p)
    local close=u and d<=a.range+65
    if u then
        if not a.profile.blink() or d<425 or d>a.range+2200 or not safeTarget(u)
            or a.boostUntil and now<a.boostUntil or close and (#session.fields==0 or inField(a.ref)
            or Combat.fieldScore(a.pos,p,0.2)>0 or Combat.health(u)<=damage(a,u)) then return false end
    elseif a~=clone or not m.blinkPush() or d<1100 or a.closeEnemies>0 then return false end
    local ab,id,limit=Combat.blinkItem(a)
    if not ab or u and (d>limit+a.range-8 or m.predictMove() and Combat.inTransit(a,u)) then return false end
    local future=u and Combat.intercept(a,u,0.32) or p
    local ahead=a.pos:Distance2D(future)
    if ahead<1 or u and ahead<d-35 and ahead<=a.range+155 then return false end
    local gap=math.max(210,math.min(480,a.range-95))
    local step=math.min(limit-2,ahead-gap)
    if u and ahead-step>a.range-12 then return false end
    local center=toward(a.pos,future,math.max(0,step))
    local side=a==clone and 1 or -1
    local partner=a==clone and main or clone
    local paired=u and m.readNumber(m.fieldMode,1,3,1)==3 and clone.joined and alive(partner.ref) and partner.target==u
        and a.profile.spells(W) and partner.profile.spells(W)
    local anchor=paired and (partner.pending and partner.pending.landing or partner.pos)
    if anchor and anchor:Distance2D(future)>partner.range+60 then anchor=nil end
    if close then
        local useful=false
        for _,z in ipairs(session.fields) do
            if z.ends>now+0.64 and z.pos:Distance2D(future)<z.r+a.range and a.pos:Distance2D(z.pos)<limit+z.r then
                useful=true break
            end
        end
        if not useful then return false end
    end
    local enemies=near(a.ref,limit+900)
    local best,cost=nil,math.huge
    local flank=paired and 180 or 125
    if u and not paired and (not alive(partner.ref) or partner.target~=u) then
        local cross=((p.x-a.pos.x)*(future.y-p.y)-(p.y-a.pos.y)*(future.x-p.x))/d
        if math.abs(cross)>35 then side=cross>0 and 1 or -1 end
    end
    local dx,dy=(future.x-a.pos.x)/ahead,(future.y-a.pos.y)/ahead
    local function consider(q)
        local travel=a.pos:Distance2D(q)
        if travel>limit or travel<(close and 245 or 205) then return end
        local predicted,current=q:Distance2D(future),q:Distance2D(p)
        if u and (predicted>a.range-12 or current>a.range-8 or current<210 or predicted<190) then return end
        local offset=dx*(q.y-a.pos.y)-dy*(q.x-a.pos.x)
        local score=math.abs(predicted-gap)+math.abs(offset-side*flank)*0.32
        if u then
            local cover=Combat.fieldScore(q,future,0.24)
            if close and cover<=0 then return end
            score=score-cover
            if anchor then
                local apart=q:Distance2D(anchor)
                if apart<158 then return end
                score=score+math.abs(apart-260)*0.72
            end
            for _,enemy in ipairs(enemies) do
                if enemy~=u then score=score+math.max(0,1040-q:Distance2D(pos(enemy)))*0.45 end
            end
        end
        if score<cost and Combat.pushPath(a.pos,q) and Combat.safeBlink(a,q,limit,enemies,u,u and 680 or 880) then
            best,cost=q,score
        end
    end
    local function offsetPoint(origin,along,across)
        return ground(Vector(origin.x+dx*along-dy*across,origin.y+dy*along+dx*across,origin.z))
    end
    for _,off in ipairs({side*flank,0,-side*flank,side*265,-side*265}) do
        consider(offsetPoint(center,0,off))
        if best and not u then break end
    end
    if u then
        if anchor then
            consider(offsetPoint(anchor,0,side*205))
            consider(offsetPoint(anchor,0,-side*205))
            consider(offsetPoint(anchor,-210,0))
        end
        for _,z in ipairs(session.fields) do
            if z.r>20 and z.ends>now+0.6 and z.pos:Distance2D(future)<z.r+a.range and a.pos:Distance2D(z.pos)<limit+z.r then
                consider(z.pos)
                consider(toward(z.pos,center,math.min(z.r-18,z.pos:Distance2D(center))))
                consider(toward(z.pos,future,math.max(0,z.r-30)))
                consider(toward(z.pos,a.pos,math.max(0,z.r-30)))
            end
        end
        if not best and not close then
            for _,r in ipairs({a.range-26,math.min(350,a.range-30)}) do
                for _,angle in ipairs({0,0.55,-0.55,1.05,-1.05}) do
                    consider(offsetPoint(future,-math.cos(angle)*r,math.sin(angle)*r))
                end
            end
        end
    end
    return best and Combat.castBlink(a,best,ab,id,u) or false
end
function Combat.blinkAid(a,reach)
    if not m.saveBlink() or not (A.CastPosition or O.DOTA_UNIT_ORDER_CAST_POSITION) or a.teleport or a.ttl>0 and a.ttl<0.8 then return false end
    local ab,id,limit=Combat.blinkItem(a)
    if not ab or a.pos:Distance2D(main.pos)>limit+reach-60 then return false end
    local home=Combat.homeWell()
    local enemies=near(a.ref,limit+650)
    local aim=toward(main.pos,home,240)
    local best,cost=nil,math.huge
    for i=0,11 do
        local angle=i*math.pi/6
        local r=math.min(420,reach-70)
        local q=ground(main.pos+Vector(math.cos(angle)*r,math.sin(angle)*r,0))
        local score=q:Distance2D(aim)
        if score<cost and a.pos:Distance2D(q)>260 and Combat.safeBlink(a,q,limit,enemies,nil,450) then best,cost=q,score end
    end
    return best and Combat.castBlink(a,best,ab,id) or false
end
function Combat.adapt(a,u)
    local s=a.defense
    if not s or s.barrier or volley(a) or Combat.waitInvis(a) then return false end
    local mark=Combat.currentMark(u)
    local recast=m.reapply() and (mark and mark.follow and now<mark.expires or s.cleanUntil and now<s.cleanUntil)
    local channel=N.IsChannellingAbility(u)
    if not (recast or channel or s.immune or s.reflect or s.purge) or N.IsLinkensProtected and N.IsLinkensProtected(u) then return false end
    local d=a.pos:Distance2D(pos(u))
    if not Combat.canOpen(a,d) then return false end
    if Combat.quickTarget(a,u,"item_sheepstick",d) or Combat.quickTarget(a,u,"item_abyssal_blade",d) then
        s.probeUntil=nil
        return true
    end
    if channel or recast then
        s.probeUntil=nil
        return Combat.thorn(a,u,false) or Combat.quickTarget(a,u,"item_orchid",d)
    end
    if not m.probe() or not s.purge or s.immune or s.reflect or s.retryAt and now<s.retryAt
        or mark or has(u,SILENCE) or has(u,"modifier_orchid_malevolence_debuff")
        or has(u,"modifier_arc_warden_flux") or (session.hard[u] or -math.huge)>now
        or Combat.heldTime(u)>0.1 or not a.profile.spells(Q) then return false end
    local other=a==main and clone or main
    local partner=other.target==u and alive(other.ref) and not Combat.helping(other)
    if partner and Combat.controlTime(other,u,"item_sheepstick")<math.huge then return false end
    local ab=a.thornEnabled and ready(a,THORN)
    if not ab or d>Combat.itemReach(a,ab) then
        if not partner or Combat.controlTime(other,u,THORN)==math.huge then return false end
        ab=nil
    end
    if d<=a.range and Combat.health(u)<=damage(a,u) then return false end
    local q=Combat.ability(a.unit,Q)
    if not q or (a.unit.mana or 0)<(A.GetManaCost(q) or 0)+(ab and A.GetManaCost(ab) or 0) then return false end
    if Engine.duo.flux(a,u) then
        s.probeUntil=now+math.min(0.65,0.22+delayOut()+(A.GetCastPoint(q) or 0))
        s.retryAt=now+3
        a.pending.probe=s
        return true
    end
    return false
end
function Engine.duo.aidField(a)
    a.stage="Engine.duo.aidField"
    if a~=clone or a.partner~=main or not clone.joined or not m.fastField() or not m.aidField()
        or not Combat.executable(a,Combat.ability(a.unit,W))
        or not a.profile.spells(W) or not main.profile.spells(W) or not m.fieldLead() or not alive(main.ref)
        or a.fieldAttempt==now or main.teleport or Combat.helping(main) or Combat.waitInvis(main)
        or not main.target or main.target~=a.target or protected(a.target) or not Combat.availableEnemy(a.target)
        or inField(main.ref) or N.IsChannellingAbility(main.ref) or main.aimAt or main.pending and main.pending.landing then return false end
    local u=a.target
    local p=pos(u)
    local gap=main.pos:Distance2D(p)
    if a.pos:Distance2D(p)<=a.range or gap>main.range or Combat.health(u)<=damage(main,u)
        or not main.pending and Combat.executable(main,Combat.ability(main.unit,W)) and rules.can_cast_ability(main.unit)
        or a.pos:Distance2D(main.pos)<160 then return false end
    local s=spell(a,W)
    if not s then return false end
    local route=Engine.duo.route(main)
    if route==false or not route and m.readNumber(m.fieldMode,1,3,1)~=3 or Combat.inTransit(a,u) then return false end
    local r,duration=fieldSize(s.ref)
    local reach=math.max(0,Combat.range(s)-8)
    local point=math.max(0,Combat.point(s))
    if a.ttl>0 and a.ttl<=point+delayOut()+0.06 then return false end
    local goal
    if route then goal=Engine.duo.forwardField(main,a,route,r,r,false)
    else goal=toward(main.pos,a.pos,math.min(r*0.6,main.pos:Distance2D(a.pos)*0.5)) end
    if not goal then return false end
    if goal:Distance2D(a.pos)>reach then
        goal=toward(a.pos,goal,reach)
        if goal:Distance2D(main.pos)>r*0.85 or route and goal:Distance2D(route.aim)>=route.projected
            or not clear(main.pos,goal) or not Combat.pushPath(main.pos,goal) then return false end
    end
    for _,z in ipairs(session.fields) do
        if z.ends>now+Combat.castLead(a,s.ref,point,goal)+0.06
            and (z.pos:Distance2D(main.pos)<=z.r or goal:Distance2D(z.pos)<math.min(z.r,r)) then return false end
    end
    a.fieldAttempt=now
    return sendField(a,s,goal,r,duration,point,main)
end
function Engine.duo.earlyField(a)
    a.stage="Engine.duo.earlyField"
    local u=a.target
    if not m.fastField() or a.fieldAttempt==now or not a.profile.spells(W) or not Combat.executable(a,Combat.ability(a.unit,W))
        or a.defense and a.defense.barrier or protected(u) or has(u,"modifier_invulnerable")
        or not N.IsKillable(u) or N.IsChannellingAbility(u) or a.protectAt==now then return false end
    local d=a.pos:Distance2D(pos(u))
    if d>a.range+145 or d<=a.range and Combat.health(u)<=damage(a,u)
        or Engine.duo.windingUp(a,u,d) or not Combat.canOpen(a,d) then return false end
    if #session.fields==1 and not N.IsRunning(u) and not N.IsRunning(a.ref) then
        local z=session.fields[1]
        if not z.second and z.ends>now+0.6 and z.pos:Distance2D(a.pos)<z.r then
            a.fieldAttempt=now
            return false
        end
    end
    local route=Engine.duo.route(a)
    local fleeing=route and route.rate>50 or route==false and N.IsRunning(u)
    if not m.sequence() and fleeing and d>a.range*0.83 and a.profile.spells(Q)
        and not has(u,"modifier_arc_warden_flux") and not (a.partner and a.partner.pending
        and a.partner.pending.target==u and a.partner.pending.effect=="modifier_arc_warden_flux")
        and Engine.duo.flux(a,u) then return true end
    if route==false or not route and d>a.range then return false end
    if field(a) then a.landedFor=nil return true end
    return false
end
-- Local combat item dispatch: never calls the shared library's item/summon scheduler.
Combat.itemSpecs={
    item_sheepstick={"enemy","Hex", "modifier_sheepstick_debuff"},
    item_abyssal_blade={"enemy","Abyssal"},
    item_orchid={"enemy","Orchid","modifier_orchid_malevolence_debuff"},
    item_rod_of_atos={"enemy","Atos","modifier_rod_of_atos_debuff",1500},
    item_gungir={"ground","Gleipnir","modifier_gungnir_debuff"},
    item_nullifier={"enemy","Nullifier","modifier_item_nullifier_mute",1100},
    item_ethereal_blade={"enemy","Ethereal","modifier_item_ethereal_blade_ethereal",1275},
    item_diffusal_blade={"enemy","Diffusal","modifier_item_diffusal_blade_slow"},
    item_disperser={"enemy","Disperser","modifier_item_diffusal_blade_slow"},
    item_harpoon={"enemy","Harpoon"},
    item_urn_of_shadows={"enemy","Urn","modifier_item_urn_damage"},
    item_spirit_vessel={"enemy","Vessel","modifier_item_spirit_vessel_damage"},
    item_medallion_of_courage={"enemy","Medallion","modifier_item_medallion_of_courage_armor_reduction"},
    item_dagon={"enemy","Дагон"},
    item_shivas_guard={"area","Shiva",nil,850},
    item_veil_of_discord={"ground","Veil","modifier_item_veil_of_discord_debuff"},
    item_bullwhip={"enemy","Bullwhip","modifier_item_bullwhip_slow"},
    item_mjollnir={"self","Mjollnir","modifier_item_mjollnir_static"},
    item_solar_crest={"self","Solar Crest","modifier_item_solar_crest_armor_addition"},
    item_lotus_orb={"self","Lotus","modifier_item_lotus_orb_active"},
    item_glimmer_cape={"self","Glimmer","modifier_item_glimmer_cape_fade"},
    item_pavise={"self","Pavise","modifier_item_pavise_shield"},
    item_black_king_bar={"buff","BKB","modifier_black_king_bar_immune"},
    item_satanic={"buff","Satanic","modifier_item_satanic_unholy"},
    item_manta={"buff","Manta"},
    item_mask_of_madness={"buff","Mask of Madness","modifier_item_mask_of_madness_berserk"},
    item_silver_edge={"buff","Silver Edge","modifier_item_silver_edge_windwalk"},
    item_invis_sword={"buff","Shadow Blade","modifier_item_invisibility_edge_windwalk"},
    item_blade_mail={"buff","Blade Mail","modifier_item_blade_mail_reflect"},
    item_bloodstone={"buff","Bloodstone","modifier_item_bloodstone_active"},
    item_drum_of_endurance={"buff","Drum","modifier_item_ancient_janggo_active"},
    item_boots_of_bearing={"buff","Bearing","modifier_item_boots_of_bearing_active"},
    item_mekansm={"buff","Mekansm"},
    item_guardian_greaves={"buff","Greaves"},
    item_pipe={"buff","Pipe","modifier_item_pipe_barrier"},
    item_crimson_guard={"buff","Crimson","modifier_item_crimson_guard_extra"},
    item_cyclone={"lift","Cyclone"},
    item_wind_waker={"lift","Wind Waker"},
    item_heavens_halberd={"enemy","Halberd","modifier_item_heavens_halberd_debuff"},
    item_soul_ring={"buff","Soul Ring"}
}
function Combat.flight(a,u,id,ab,fallback)
    local travel=0
    if fallback then
        local v=special(ab,"projectile_speed")
        travel=a.pos:Distance2D(pos(u))/(v>100 and v or fallback)
    end
    local untilTime=now+math.max(0.35,Combat.castWindow(a,ab,nil,pos(u))+travel+0.12)
    session.itemFlights=session.itemFlights or {}
    local row=session.itemFlights[u] or {}
    session.itemFlights[u]=row
    row[id]=untilTime
    a.pending.itemFlight=untilTime
    if id==ETHEREAL and m.ethereal() then
        session.ethereal[u]=untilTime
        a.pending.ethereal=untilTime
    end
end
function Combat.localItem(a,u,id,d)
    a.stage="item.local."..id
    local spec=Combat.itemSpecs[id] or (id:match("^item_dagon_%d+$") or id=="item_dagon_upgraded") and Combat.itemSpecs.item_dagon
    local ab=ready(a,id)
    if not ab and id=="item_dagon_5" then ab=dagon(a) end
    if not ab then return false end
    if not spec then
        if id==Q or id==W or id==F or id==D or id==THORN or Combat.blinks[id] or id==PIKE then return false end
        session.unknownItems=session.unknownItems or {}
        if session.telemetry and not session.unknownItems[id] then
            session.unknownItems[id]=true
            report("Unsupported combat item: "..id)
        end
        return false
    end
    local kind,caption,effect,extra=spec[1],spec[2],spec[3],spec[4]
    local row=session.itemFlights and session.itemFlights[u]
    if kind=="enemy" or kind=="ground" or kind=="lift" then
        if not Combat.availableEnemy(u) or protected(u) or not Combat.canOpen(a,d) then return false end
        if effect and has(u,effect) and not controlItems[id] or row and (row[id] or 0)>now then return false end
        local reach=Combat.itemReach(a,ab)
        if reach<=0 then return false end
        if controlItems[id] and not Combat.controlAllowed(a,u,id,ab) then return false end
        if id=="item_harpoon" and (d<a.range+45 or Combat.heldTime(u)>0.4) then return false end
        if kind=="lift" and not N.IsChannellingAbility(u) then return false end
        if id==ETHEREAL and Combat.etherealFlying(u) then return false end
        if m.ethereal() and id:match("^item_dagon") and Combat.etherealFlying(u) then return false end
        if kind=="ground" then
            local current=pos(u)
            local p=Combat.predict(a,u,math.min(0.8,Combat.impactTime(a,u,id,ab)),0) or current
            local radius=special(ab,"radius")
            if radius<50 or radius>1600 then radius=id=="item_gungir" and 350 or 500 end
            if a.pos:Distance2D(p)>reach then
                if a.pos:Distance2D(p)>reach+radius*0.75 then return false end
                p=toward(a.pos,p,math.max(0,reach-6))
            end
            if not Combat.castItemPoint(a,ab,p,u,caption) then return false end
        else
            if d>reach or not use(a,ab,u,caption) then return false end
        end
        if id=="item_sheepstick" then Combat.followHex(a,u)
        elseif id=="item_orchid" then Combat.reserveSilence(a,u)
        end
        if effect or controlItems[id] or extra then Combat.flight(a,u,id,ab,kind=="enemy" and extra or nil) end
        return true
    end
    if not Combat.canAttack(a.ref,u) and d>a.range+125 then return false end
    if id=="item_mjollnir" then
        local other=a.partner
        local function eligible(ref)
            return alive(ref) and Combat.interactable(ref) and not has(ref,effect)
                and (ref==a.ref or a.pos:Distance2D(pos(ref))<=Combat.itemReach(a,ab))
                and not (other and other.staticShield and other.staticShield.ref==ref and now<other.staticShield.untilTime)
                and not (other and other.pending and other.pending.item==id and other.pending.target==ref)
        end
        local function attacks(ref)
            local count=0
            if N.GetAttackTarget then
                for _,enemy in ipairs(a.enemies or {}) do
                    if seen(enemy) and N.IsAttacking(enemy) and N.GetAttackTarget(enemy)==ref then count=count+1 end
                end
            end
            return count
        end
        local selfOK=eligible(a.ref)
        local recipient=selfOK and a.ref or nil
        if other and other.ref and eligible(other.ref) then
            local incoming=attacks(other.ref)
            if incoming>0 and (not selfOK or incoming>attacks(a.ref)) then recipient=other.ref end
        end
        if recipient and d<=a.range+180 and use(a,ab,recipient,"Mjollnir") then
            a.staticShield={ref=recipient,untilTime=now+0.35}
            return true
        end
        return false
    end
    if effect and has(a.ref,effect) then return false end
    local health=hp(a.ref)
    if kind=="area" then
        if protected(u) or Combat.etherealFlying(u) then return false end
        local radius=special(ab,"blast_radius")
        if radius<50 or radius>1800 then radius=extra or 600 end
        return d<=radius and use(a,ab,nil,caption) or false
    end
    if d>a.range+180 then return false end
    if id=="item_black_king_bar" and a.closeEnemies<m.readNumber(a.profile.bkb,0,5,2) then return false end
    if id=="item_satanic" and health>=50 then return false end
    if id=="item_manta" and (m.readNumber(a.profile.manta,1,4,1)~=3 or a.ttl>0 and a.ttl<0.7) then return false end
    if id=="item_mask_of_madness" then
        for _,name in ipairs(a.profile.spells()) do
            if Combat.executable(a,Combat.ability(a.unit,name)) and rules.can_cast_ability(a.unit) then return false end
        end
    end
    if (id=="item_silver_edge" or id=="item_invis_sword") and not Combat.canAttack(a.ref,u) then return false end
    if (id=="item_glimmer_cape" or id=="item_blade_mail" or id=="item_bloodstone" or id=="item_pipe" or id=="item_crimson_guard") and not danger(a) then return false end
    if (id=="item_mekansm" or id=="item_guardian_greaves") and health>=65 then return false end
    if id=="item_soul_ring" and (health<65 or type(a.unit.mana)~="number" or a.unit.mana>=150) then return false end
    if kind=="self" then
        return Combat.interactable(a.ref) and use(a,ab,a.ref,caption) or false
    end
    return use(a,ab,nil,caption)
end
function Combat.runItems(a,u,d,controlOnly,hardOnly)
    if not a.itemPlan or not rules.can_cast_item(a.unit) or Combat.waitInvis(a) or volley(a)
        or not safeTarget(u) or reflect(u) or Combat.helping(a) then return false end
    for _,id in ipairs(a.itemPlan) do
        local hard=id=="item_sheepstick" or id=="item_abyssal_blade"
        local control=controlItems[id] or id=="item_orchid"
        if (not controlOnly or control) and (not hardOnly or hard) then
            if Combat.localItem(a,u,id,d) then return true end
        end
    end
    return false
end

function Engine.duo.fight(a,u)
    a.stage="Engine.duo.fight"
    if not safeTarget(u) then return stop(a,"Нет обзора") end
    local d=a.pos:Distance2D(pos(u))
    focus.distance=d
    if d>math.max(2400,a.range+1400) and not volley(a) then return Engine.duo.approach(a,u) end
    local barrier=a.defense and a.defense.barrier
    if barrier then
        if barrier=="immune" and m.timedSpark() and a.profile.spells(F) and not Combat.waitInvis(a) and not Engine.duo.windingUp(a,u,d) then
            local ab=Combat.ability(a.unit,F)
            local normal=Combat.remaining(u,"modifier_black_king_bar_immune")
            local item=Combat.remaining(u,"modifier_item_black_king_bar_immune")
            local left=math.max(normal<math.huge and normal or 0,item<math.huge and item or 0)
            if ab and left>0 and left<=armTime(ab)+Combat.castLead(a,ab,nil,pos(u))-0.04
                and Engine.duo.spark(a,u,true) then return true end
        end
        if not Combat.waitInvis(a) and d<=a.range and a.profile.spells(W) and field(a) then return true end
        if barrier=="aeon" then
            local ab=Combat.ability(a.unit,F)
            local remaining=Combat.remaining(u,"modifier_item_aeon_disk_buff")
            if ab and remaining>0 and remaining<=armTime(ab)+Combat.castLead(a,ab,nil,pos(u))
                and a.profile.spells(F) and not Combat.waitInvis(a) and not Engine.duo.windingUp(a,u,d) and Engine.duo.spark(a,u,true) then return true end
            return stop(a,"Aeon Disk")
        end
        if barrier=="reflect" and not Combat.waitInvis(a) and a.profile.spells(F) and Engine.duo.spark(a,u) then return true end
        return Engine.duo.strike(a,u)
    end
    if N.IsLinkensProtected and N.IsLinkensProtected(u)
        and ((session.links[u] or -math.huge)>now or m.link() and m.linkFallback()) then
        if not Combat.waitInvis(a) and not Engine.duo.windingUp(a,u,d)
            and not Combat.inTransit(a,u) and d<=a.range and Combat.health(u)>damage(a,u) then
            if a.profile.spells(W) and field(a) then return true end
            if not N.IsRunning(u) and a.profile.spells(F) and Engine.duo.spark(a,u) then return true end
        end
        return Engine.duo.strike(a,u)
    end
    if not Combat.canOpen(a,d) then
        local remain=focus:invul_duration(true) or 0
        local ab=Combat.ability(a.unit,F)
        if ab and remain>0 and remain<=armTime(ab)+Combat.castLead(a,ab,nil,pos(u))
            and a.profile.spells(F) and Engine.duo.spark(a,u) then return true end
        if a==clone and d>a.range and not protected(u) and remain>0 then return Engine.duo.approach(a,u) end
        if remain<=0 and Combat.availableEnemy(u) and not has(u,"modifier_item_aeon_disk_buff")
            and Combat.canAttack(a.ref,u) and not Combat.waitInvis(a) then
            return Engine.duo.strike(a,u)
        end
        if remain<=0 and Engine.duo.basic(a,u) then return true end
        return stop(a,"Защита цели")
    end
    if Combat.waitInvis(a) then return Engine.duo.strike(a,u) end
    if Combat.thorn(a,u,true) then return true end
    if N.IsAttacking(a.ref) and Engine.duo.windingUp(a,u,d) then a.action="Атака" return true end
    local lastHit=d<=a.range and Combat.health(u)<=damage(a,u) and Combat.canAttack(a.ref,u)
    if m.finish() and (a==clone or m.adaptive() and Engine.duo.dagonEnabled(a)) and not protected(u) and not Combat.etherealFlying(u) and not (lastHit and not N.IsRunning(u)
        and (not a.nextAttack or now>=a.nextAttack)) then
        local ab=dagon(a)
        if ab and (not session.dagon or session.dagon.target~=u or now>=session.dagon.expires)
            and d<=Combat.itemReach(a,ab) and rules.predict_magic_damage and (rules.predict_magic_damage(u,a.ref,special(ab,"damage"),0) or 0)>=Combat.health(u)
            and use(a,ab,u,"Дагон") then
            session.dagon={target=u,expires=now+Combat.impactTime(a,u,"item_dagon",ab)+0.12}
            return true
        end
    end
    if lastHit then return attack(a,u,"Добивание") end
    local disable=has(u,"modifier_sheepstick_debuff") or has(u,"modifier_lion_voodoo")
        or (session.hard[u] or -math.huge)>now
    if not disable and (Combat.thorn(a,u,false) or Combat.quickTarget(a,u,"item_orchid",d)) then return true end
    if Combat.attackBuff(a,u,d) then return true end
    if Combat.quickTarget(a,u,"item_rod_of_atos",d) then return true end
    local probing=a.defense and a.defense.probeUntil and now<a.defense.probeUntil
    if not probing and not disable and not N.IsChannellingAbility(u) and m.readNumber(a.profile.pike,1,3,3)==3 then
        local controlled=m.chain() and ((session.holds[u] or -math.huge)>now or Combat.heldTime(u)>0.1)
        if not controlled and d<=a.range and not inField(a.ref) and pike(a,u,false) then return true end
    end
    if session.dagon and session.dagon.target==u and now<session.dagon.expires then return Engine.duo.strike(a,u) end
    if Combat.runItems(a,u,d,false) then return true end
    -- Manta and other tracked Arc illusions are dispatched by Engine.squad.
    local selected=a.profile.spells
    local pending=a.partner and a.partner.pending
    local split=session.rage and m.parallel() and m.adaptive() and pending and pending.target==u
        and pending.effect=="modifier_arc_warden_flux" and not pending.link and now<pending.untilTime
        and selected(F) and selected(Q) and not Combat.inTransit(a,u)
    if split and Engine.duo.spark(a,u) then return true end
    local opening=m.sequence() and selected(Q)
    if m.sequence() and selected(W) and d<=a.range and field(a) then return true end
    if opening and Engine.duo.flux(a,u) then return true end
    for _,id in ipairs(selected()) do
        if id==Q and not opening and Engine.duo.flux(a,u) or id==F and not split and Engine.duo.spark(a,u) or id==W and d<=a.range and field(a) then return true end
    end
    return Engine.duo.strike(a,u)
end

local buildings={C_DOTA_BaseNPC_Tower=true,C_DOTA_BaseNPC_Barracks=true,C_DOTA_BaseNPC_Fort=true}
function Combat.baseUnit(u)
    local class=E.GetClassName(u)
    if class=="C_DOTA_BaseNPC_Fort" then return true end
    if buildings[class] or N.IsLaneCreep(u) then return false end
    local name=N.GetUnitName(u)
    if class=="C_DOTA_Unit_Fountain" or name=="dota_fountain" or name=="npc_dota_fountain" then
        Combat.rememberWell(u)
    end
    return name=="npc_dota_goodguys_fort" or name=="npc_dota_badguys_fort"
end
function Combat.guardedBuilding(u)
    return has(u,"modifier_fountain_glyph") or has(u,"modifier_backdoor_protection_active")
        or has(u,"modifier_invulnerable") or N.IsInvulnerable and N.IsInvulnerable(u)
end
local routes={
    {Vector(-6300,-6150,0),Vector(-6300,6050,0),Vector(6250,6050,0)},
    {Vector(-6300,-5670,0),Vector(0,0,0),Vector(6250,5625,0)},
    {Vector(-6300,-6150,0),Vector(6250,-6150,0),Vector(6250,6050,0)}
}
local function project(p,preferred,only)
    local best,min=nil,math.huge
    for lane,path in ipairs(routes) do
        for i=1,2 do
            local u,v=path[i],path[i+1]
            local dx,dy=v.x-u.x,v.y-u.y
            local t=math.max(0,math.min(1,((p.x-u.x)*dx+(p.y-u.y)*dy)/(dx*dx+dy*dy)))
            local q=Vector(u.x+t*dx,u.y+t*dy,p.z)
            local dist=q:Distance2D(p)
            local score=dist-(preferred==lane and 420 or 0)
            if (not only or lane==only) and score<min then
                best,min={lane=lane,segment=i,p=q,gap=dist},score
            end
        end
    end
    return best
end
local function laneProgress(site)
    local path=routes[site.lane]
    local first=path[1]:Distance2D(path[2])
    local along=site.segment==1 and path[1]:Distance2D(site.p) or first+path[2]:Distance2D(site.p)
    return hero.team==3 and first+path[2]:Distance2D(path[3])-along or along
end
local function forward(a)
    local site=project(a.pos,a.track,a.fixedLane)
    local path=routes[site.lane]
    local step=hero.team==3 and -1 or 1
    local i=step==1 and site.segment+1 or site.segment
    a.track=site.lane
    if site.p:Distance2D(path[i])<480 and path[i+step] then i=i+step end
    local goal=toward(site.p,path[i],math.min(1900,site.p:Distance2D(path[i])))
    if not path[i+step] and site.p:Distance2D(path[i])<480 then
        goal=routes[2][step==1 and 3 or 1]
    end
    return goal
end
function Combat.spawnLane()
    local mode=m.travel() and m.readNumber(m.tpMode,1,6,1) or 1
    if mode==2 and session.cursorAvailable then
        local cursor=Input.GetWorldCursorPos()
        if cursor then return cursor end
    end
    local fixed=mode>=3 and mode<=5 and mode-2 or nil
    if not fixed then
        local best,min=nil,1700
        for _,v in pairs(E.GetUnitsInRadius(main.ref,min,FOE,false) or {}) do
            if seen(v) and N.IsLaneCreep(v) and not N.IsWaitingToSpawn(v) then
                local p=pos(v)
                local d=main.pos:Distance2D(p)
                if d<min and Combat.pushPath(main.pos,p) then best,min=p,d end
            end
        end
        if best then return toward(main.pos,best,math.max(0,min-main.range*0.72)) end
    end
    return forward({pos=main.pos,fixedLane=fixed})
end
local function neutral(u)
    if not seen(u) or N.IsWaitingToSpawn(u) or N.IsLaneCreep(u) or N.IsBoss and N.IsBoss(u) then return false end
    local team=E.GetTeamNum(u)
    if team==hero.team or team~=4 and not (N.IsNeutral and N.IsNeutral(u)) then return false end
    local name=N.GetUnitName(u) or ""
    if name:find("roshan",1,true) or name:find("miniboss",1,true) or name:find("tormentor",1,true) then return false end
    return (N.IsCreep and N.IsCreep(u) or name:find("npc_dota_neutral_",1,true)) and not (N.IsAncient and N.IsAncient(u))
end
local function scan(a,force)
    if not force and a.refresh and now<a.refresh and a.strategy==m.readNumber(m.lane,1,3,1) then return end
    local interval=a.ttl>0 and a.ttl<2 and 0.15 or a.camp and a.camp.target and 0.38 or 0.24
    if session.fastWave and a.mode=="lane" then
        interval=(a.camp and a.camp.target) and 0.16 or 0.12
    end
    a.refresh,a.strategy=now+interval,m.readNumber(m.lane,1,3,1)
    a.destinations,a.monsters,a.waves,a.localWaves={},{},{},{}
    local radius=math.max(1850,a.range+480)+320
    local escort=a.mode=="escort"
    local localSeen={}
    local function collect(u,isTower)
        if not u or localSeen[u] then return end
        localSeen[u]=true
        if not alive(u) or E.IsDormant(u) or N.IsWaitingToSpawn(u) then return end
        local team=E.GetTeamNum(u)
        if team==hero.team then
            if escort or not a.tpReady then return end
            local creep=N.IsLaneCreep(u)
            if creep and a.tpBoots or not creep and (isTower or E.GetClassName(u)=="C_DOTA_BaseNPC_Tower") then
                a.destinations[#a.destinations+1]={u=u,creep=creep}
            elseif not creep and not isTower then localSeen[u]=nil end
        elseif not escort and N.IsLaneCreep(u) and seen(u) then
            a.waves[#a.waves+1]=u
            if a.pos:Distance2D(pos(u))<=radius then a.localWaves[#a.localWaves+1]=u end
        elseif not escort and team==(hero.team==2 and 3 or 2) and Combat.baseUnit(u) then
            session.ancient=u
        elseif (team==4 or N.IsNeutral and N.IsNeutral(u)) and neutral(u) and a.pos:Distance2D(pos(u))<2150 then
            a.monsters[#a.monsters+1]=u
        end
    end
    if escort then
        for _,u in pairs(E.GetUnitsInRadius(a.ref,1850,FOE,false) or {}) do collect(u) end
        if NPCs.InRadius then
            for _,u in pairs(NPCs.InRadius(a.pos,1850,hero.team,Enum.TeamType.TEAM_BOTH or FOE) or {}) do collect(u) end
        end
        if #a.monsters>0 then a.escortProbe=nil return end
        if a.escortProbe and now<a.escortProbe and a.pos:Distance2D(a.probeOrigin)<340 then return end
        a.escortProbe,a.probeOrigin=now+0.85,Combat.snapshot(a.pos)
    end
    if NPCs.GetAll then
        if not session.npcScan or now>=session.npcScan then
            session.npcScan,session.npcs=now+0.12,NPCs.GetAll() or {}
        end
        for _,u in pairs(session.npcs) do collect(u) end
    else for i=1,NPCs.Count() do collect(NPCs.Get(i)) end end
    if not escort and a.tpReady and Towers.GetAll then
        for _,u in pairs(Towers.GetAll() or {}) do
            if validRef(u) and E.IsSameTeam(u,a.ref) then collect(u,true) end
        end
    end
end
function Engine.push.forecast(u,delay)
    local hp=Combat.readHealth(u)
    if not hp then return 0 end
    local hits=m.shots() and session.hits[u]
    if hits then
        local horizon=now+delay
        for _,h in ipairs(hits) do
            if h.land>now and h.land<=horizon then hp=hp-h.hit end
        end
    end
    return hp
end
function Engine.push.attackTime(a,u,d)
    local flight=N.GetAttackProjectileSpeed and N.GetAttackProjectileSpeed(a.ref) or 0
    local point=N.GetAttackAnimationTime and N.GetAttackAnimationTime(a.ref) or 0.3
    local walk=math.max(0,d-a.range)/speed(a.ref)
    local turn=Combat.faceTime(a,pos(u))
    local release=math.max(walk,math.min(0.35,turn),(a.nextAttack or now)-now)
    return release+point+delayOut()+math.min(d,a.range)/(flight>0 and flight or 900)
end
function Engine.push.interceptWave(a,u)
    local p=pos(u)
    local prior=a.waveSample
    if not N.IsRunning(u) then a.waveSample=nil return p end
    if not prior or prior.u~=u or now-prior.at>0.6 then
        a.waveSample={u=u,p=Vector(p.x,p.y,p.z),at=now}
        return p
    end
    local dt=now-prior.at
    if dt<0.08 then return prior.lead or p end
    a.waveSample={u=u,p=Vector(p.x,p.y,p.z),at=now}
    local moved=prior.p:Distance2D(p)
    local d=a.pos:Distance2D(p)
    if moved<10 or moved>dt*650 or d<a.range+100 then return p end
    local run=speed(a.ref)
    local vx,vy=(p.x-prior.p.x)/dt,(p.y-prior.p.y)/dt
    local closing=((a.pos.x-p.x)*vx+(a.pos.y-p.y)*vy)/math.max(1,d)
    local ahead=math.min(1.45,(d-a.range+60)/math.max(115,run+closing))
    local predicted=toward(p,prior.p,-math.min(520,moved/dt*ahead))
    if not clear(p,predicted) or a.pos:Distance2D(predicted)>a.reach then return p end
    a.waveSample.lead=predicted
    return predicted
end
local function creepHealth(a,u,d)
    if has(u,"modifier_invulnerable") or has(u,"modifier_fountain_glyph") then return 0 end
    local health=Combat.readHealth(u)
    if not health then return 0 end
    if a.shot==u and a.lethalUntil and now<a.lethalUntil and health<=damage(a,u) then return 0 end
    local hits=session.hits[u]
    if not hits or not m.shots() then return health end
    return Engine.push.forecast(u,Engine.push.attackTime(a,u,d)-0.05)
end
function Engine.push.routeGoal(a)
    local home=Combat.homeWell()
    local goal=forward(a)
    local best,score=nil,math.huge
    local groups,sites={},{}
    for _,u in ipairs(a.waves) do
        if seen(u) and not Combat.guardedBuilding(u) then
            local site=project(pos(u),a.fixedLane)
            if not a.fixedLane or site.lane==a.fixedLane then
                local bucket=site.lane*1000+math.floor(laneProgress(site)/650)
                groups[bucket]=(groups[bucket] or 0)+1
                sites[u]={lane=site.lane,bucket=bucket}
            end
        end
    end
    for _,u in ipairs(a.waves) do
        local site=sites[u]
        if site then
            local p=pos(u)
            local d=a.pos:Distance2D(p)
            local rank=d
            if a.strategy==2 and alive(hero.ref) then rank=rank+math.max(0,2700-hero.pos:Distance2D(p)) end
            if a.strategy==3 then rank=0.25*d+p:Distance2D(home) end
            if a.objective==u then rank=rank-420 end
            if a.strategy==2 and site.lane~=a.track then rank=rank+360 end
            local key=site.bucket
            local count=groups[key]+0.5*((groups[key-1] or 0)+(groups[key+1] or 0))
            if a.ttl<=0 or a.ttl>5 then rank=rank-math.min(4,count-1)*115 end
            if rank<score and (d<=a.reach or a.tpReady) and (a.strategy==3 or d<3600 and p:Distance2D(home)>a.pos:Distance2D(home)-550)
                and not Combat.waveBlocked(a,p) and Combat.pushPath(a.pos,p)
                and creepHealth(a,u,d)>0 and not Combat.defended(a,u,p) then best,score=u,rank end
        end
    end
    a.objective=best
    if best then return Engine.push.interceptWave(a,best) end
    a.waveSample=nil
    return goal
end
function Engine.push.travelItem(a)
    a.tpBoots=false
    if not m.travel() or a.teleport or a.dist<1250 or a.ttl>0 and a.ttl<5.5 then return end
    local tp=a.unit:item("item_tpscroll",true)
    if not validRef(tp) and N.GetItem then tp=N.GetItem(a.ref,"item_tpscroll",true) end
    if not validRef(tp) then
        tp=nil
        for i=16,15,-1 do
            local ref=slotItem(a.ref,i)
            if ref and itemName(ref)=="item_tpscroll" then tp=ref break end
        end
    end
    if not validRef(tp) or now<(a.retry[tp] or -math.huge) or (A.GetCooldown(tp) or 0)>0
        or A.CanBeExecuted(tp)~=-1 or Combat.inFlight(tp)
        or A.IsCastable and not A.IsCastable(tp,a.unit.mana or 0) then return end
    a.tpBoots=not not (has(a.ref,"modifier_item_boots_of_travel") or has(a.ref,"modifier_item_boots_of_travel_2")
        or findItem(a,"item_travel_boots") or findItem(a,"item_travel_boots_2"))
    if not a.tpBoots then
        if not m.scroll() then return end
        local charges=Item and Item.GetCurrentCharges and Item.GetCurrentCharges(tp)
        if charges==nil and A.GetCurrentCharges then charges=A.GetCurrentCharges(tp) end
        if charges and charges<=0 then return end
    end
    local channel=special(tp,"channel_time")
    if not (channel>=2 and channel<=8) then channel=3.25 end
    a.tpTime=channel+delayOut()*2+0.18
    if a.ttl>0 and a.ttl<=a.tpTime+1.5 then return end
    return tp
end
function Engine.push.survives(a,u,creep)
    local list=session.hits[u]
    if not list or has(u,"modifier_fountain_glyph") then return true end
    local left,cap=Combat.readHealth(u),Combat.maxHealth(u)
    if not left or not cap then return false end
    local untilTime=now+(a.tpTime or 3.6)
    for _,h in ipairs(list) do
        if h.land>now and h.land<=untilTime then left=left-h.hit end
    end
    return left>math.max(1,cap*(creep and 0.26 or 0.12))
end
function Engine.push.watch()
    if not m.travel() or not m.radar() or session.visibleAt~=now then
        session.travelTracks=nil
        return
    end
    local tracks=session.travelTracks or {}
    for _,v in ipairs(session.visiblePoints) do
        local u=v.ref
        local sample=clone.tracks and clone.tracks[u] or Combat.sample(tracks[u],u)
        if sample then sample.seen=now end
        tracks[u]=sample
    end
    for u,v in pairs(tracks) do if v.seen~=now then tracks[u]=nil end end
    session.travelTracks=tracks
end
function Engine.push.inbound(a,p,ignore)
    if not session.travelTracks or not m.radar() then return false end
    local time=math.min(2.6,a.tpTime or 3)
    for u,sample in pairs(session.travelTracks) do
        if u~=ignore and sample.seen==now then
            local eta=Combat.arrival(sample,p,960)
            if eta and eta<=time then return true end
        end
    end
    return false
end
function Engine.push.safeArrival(a,u,creep)
    if not alive(u) or E.IsDormant(u) or not E.IsSameTeam(u,hero.ref) or N.IsWaitingToSpawn(u)
        or creep and (not a.tpBoots or not N.IsLaneCreep(u))
        or hp(u)<(creep and 68 or 35) or not Engine.push.survives(a,u,creep) then return false end
    local p=pos(u)
    if a.badLanding and now<a.badUntil and p:Distance2D(a.badLanding)<425 then return false end
    return p:Distance2D(Combat.enemyWell())>=1700 and not near(u,1300,true) and not Engine.push.inbound(a,p)
        and #(Towers.InRadius(p,980,hero.team,FOE) or {})==0
end
function Engine.push.rankTravel(a)
    local home=Combat.homeWell()
    local origin=a.pos:Distance2D(home)
    local run=speed(a.ref)
    local cost=run*(a.tpTime or 3.6)
    local budget=a.ttl>0 and math.max(0,a.ttl-(a.tpTime or 3.6))*run+a.range or math.huge
    local lanes={{},{},{}}
    for _,v in ipairs(a.waves) do
        if seen(v) and not has(v,"modifier_fountain_glyph") then
            local q=pos(v)
            local site=project(q)
            local lane=lanes[site.lane]
            lane[#lane+1]={p=q,walk=a.pos:Distance2D(q),base=q:Distance2D(home),ref=v}
        end
    end
    local candidates={}
    for _,entry in ipairs(a.destinations) do
        local u=entry.u
        if alive(u) and not E.IsDormant(u) then
            local p=pos(u)
            local dist=a.pos:Distance2D(p)
            if dist>=1950 then
                local site=project(p)
                local advance=p:Distance2D(home)-origin
                local score=-math.huge
                local wave
                if a.strategy~=3 and advance>cost then
                    score=advance-cost-0.18*math.max(0,dist-advance)
                end
                for _,goal in ipairs(lanes[site.lane]) do
                    local left=p:Distance2D(goal.p)
                    local saved=goal.walk-left-cost
                    if saved>0 and left<=math.min(3400,budget) then
                        local value=1800+math.min(4800,saved)+math.max(0,2500-left)
                        if a.strategy==3 then value=value+math.max(0,9000-goal.base) end
                        if value>score then score,wave=value,goal.ref end
                    end
                end
                if score>0 then
                    score=score+hp(u)*3+(entry.creep and 0 or 120)-math.min(550,site.gap*0.16)
                    if a.strategy==2 and alive(hero.ref) then score=score-math.max(0,3200-hero.pos:Distance2D(p)) end
                    candidates[#candidates+1]={u=u,creep=entry.creep,score=score,wave=wave,lane=site.lane}
                end
            end
        end
    end
    table.sort(candidates,function(x,y)return x.score>y.score end)
    a.landings=candidates
end
function Engine.push.castTravel(a,tp,p,lane)
    if p:Distance2D(Combat.enemyWell())<1700 then return false end
    if not order(a,O.DOTA_UNIT_ORDER_CAST_POSITION,nil,p,tp) then
        a.badLanding,a.badUntil=Vector(p.x,p.y,p.z),now+1.6
        return false
    end
    if Data.mark_cast_in_flight then Data.mark_cast_in_flight(tp) end
    a.refresh,a.landings,a.camp=nil,nil,nil
    a.teleport={item=tp,dest=Vector(p.x,p.y,p.z),origin=Vector(a.pos.x,a.pos.y,a.pos.z),untilTime=now+math.max(0.55,delayOut()*2+0.35),lane=lane,mode=a.tpMode or 1}
    return acknowledge(a,tp,"Телепорт")
end
function Engine.push.rankLane(a,number)
    local candidates,waves={},{{},{},{}}
    local automatic=number==4
    local style=m.readNumber(m.landing,1,3,1)
    if automatic or style==2 then
        for _,u in ipairs(a.waves) do
            if seen(u) then
                local p=pos(u)
                local site=project(p)
                if site.gap<1350 then
                    local wave=waves[site.lane]
                    if N.IsRunning(u) and E.GetRotation then
                        local rot=E.GetRotation(u)
                        local dir=rot and rot:GetForward()
                        if dir then
                            local walk=math.min(950,speed(u)*math.min(3,a.tpTime or 2.5))
                            local aim=ground(Vector(p.x+walk*dir.x,p.y+walk*dir.y,p.z))
                            if clear(p,aim) and project(aim,site.lane).lane==site.lane then p=aim end
                        end
                    end
                    wave[#wave+1]=p
                end
            end
        end
    end
    local enemies=automatic and Heroes and Heroes.GetAll and Combat.heroes() or {}
    for _,entry in ipairs(a.destinations) do
        local u=entry.u
        if alive(u) and not E.IsDormant(u) then
            local p=pos(u)
            local site=project(p)
            if (automatic or site.lane==number) and site.gap<=1350 then
                local progress=laneProgress(site)
                local score=progress-0.2*site.gap
                if automatic then
                    score=progress/(site.lane==2 and 16850 or 24700)*8000+hp(u)*2
                    for _,v in pairs(enemies) do
                        if hostile(v) then score=score-math.max(0,3300-pos(v):Distance2D(p))*1.8 end
                    end
                    if alive(main.ref) then score=score-math.max(0,3000-main.pos:Distance2D(p)) end
                end
                if style==2 or automatic then
                    local gap=math.huge
                    for _,q in ipairs(waves[site.lane]) do gap=math.min(gap,p:Distance2D(q)) end
                    if style==2 then score=score*0.15+math.max(0,5500-gap)
                    else score=score+math.max(0,3500-gap) end
                end
                if style==3 and not entry.creep then score=score+30000 end
                candidates[#candidates+1]={u=u,creep=entry.creep,score=score,lane=site.lane}
            end
        end
    end
    table.sort(candidates,function(x,y)return x.score>y.score end)
    a.landings=candidates
end
function Engine.push.requestedTravel(a,tp)
    a.stage="Engine.push.requestedTravel"
    local saving=speed(a.ref)*(a.tpTime or 3.6)
    if a.tpMode==2 then
        if not session.cursorAvailable then return false end
        local cursor=Input.GetWorldCursorPos()
        if not cursor then return false end
        local direct=a.pos:Distance2D(cursor)
        if direct<=saving then return false end
        local radius=m.readNumber(m.tpRadius,250,2500,1000)
        local best
        for _,entry in ipairs(a.destinations) do
            local u=entry.u
            if alive(u) and not E.IsDormant(u) then
                local p=pos(u)
                local gap=p:Distance2D(cursor)
                if gap<=radius and direct-gap>saving and a.pos:Distance2D(p)>=1950 and Engine.push.safeArrival(a,u,entry.creep) then
                    best,radius=p,gap
                end
            end
        end
        if best then return Engine.push.castTravel(a,tp,best,project(best).lane) end
    else
        local origin=project(a.pos,a.track)
        local progress=laneProgress(origin)
        for _,entry in ipairs(a.landings or {}) do
            local u,number=entry.u,entry.lane
            if alive(u) and not E.IsDormant(u) then
                local p=pos(u)
                if a.pos:Distance2D(p)>=1950 then
                    local site=project(p)
                    local same=origin.lane==number and origin.gap<=1350
                    if site.lane==number and site.gap<=1350 and (not same or laneProgress(site)>progress+saving)
                        and Engine.push.safeArrival(a,u,entry.creep) then return Engine.push.castTravel(a,tp,p,number) end
                end
            end
        end
    end
    return false
end
function Engine.push.autoTravel(a,tp)
    if not tp then return false end
    if a.camp and a.camp.target and neutral(a.camp.target) then
        local victim=a.camp.target
        if a.pos:Distance2D(pos(victim))<=a.range and (not a.objective or Combat.health(victim)<=damage(a,victim)) then return false end
    end
    local cost=speed(a.ref)*(a.tpTime or 3.6)
    for _,entry in ipairs(a.landings or {}) do
        local u=entry.u
        if Engine.push.safeArrival(a,u,entry.creep) then
            local p=pos(u)
            local wave=entry.wave
            local useful=not wave or seen(wave) and a.pos:Distance2D(pos(wave))-p:Distance2D(pos(wave))>cost
            if useful and a.pos:Distance2D(p)>=1850 and Engine.push.castTravel(a,tp,p,entry.lane) then return true end
        end
    end
    return false
end
function Engine.push.sparkCenter(origin,coords,reach,radius,minimum)
    if #coords<minimum or reach<=0 or radius<=0 then return end
    local rr,reach2=radius*radius,reach*reach
    local best,minSpread,bestX,bestY=minimum-1,math.huge
    local function consider(x,y)
        local vx,vy=x-origin.x,y-origin.y
        local d2=vx*vx+vy*vy
        if d2>reach2 then
            local factor=reach/math.sqrt(d2)
            x,y=origin.x+vx*factor,origin.y+vy*factor
        end
        local count,sum,worst,nearest,first,pair=0,0,0,math.huge,nil,false
        for i,p in ipairs(coords) do
            local dx,dy=p.x-x,p.y-y
            local gap=dx*dx+dy*dy
            if gap<=rr then
                if count==0 then first=p
                elseif count==1 then
                    local ux,uy=first.x-p.x,first.y-p.y
                    pair=ux*ux+uy*uy<=rr
                end
                if gap<nearest then nearest=gap end
                count,sum=count+1,sum+gap
                if gap>worst then worst=gap end
            elseif count+#coords-i<best then return end
        end
        if count<minimum then return end
        if count==2 and not pair or count>=3 and worst>rr*0.72 and nearest>rr*0.32 then return end
        local spread=worst+sum/count
        if count>best or count==best and spread<minSpread then
            bestX,bestY,best,minSpread=x,y,count,spread
        end
    end
    local sx,sy=0,0
    for _,p in ipairs(coords) do sx,sy=sx+p.x,sy+p.y end
    consider(sx/#coords,sy/#coords)
    if best<#coords then
        for _,p in ipairs(coords) do consider(p.x,p.y) end
        local limit=math.min(12,#coords)
        for i=1,limit-1 do
            local p=coords[i]
            for j=i+1,limit do
                local q=coords[j]
                local dx,dy=q.x-p.x,q.y-p.y
                local d2=dx*dx+dy*dy
                if d2>1 and d2<=4*rr then
                    local x,y=(p.x+q.x)*0.5,(p.y+q.y)*0.5
                    consider(x,y)
                    if best<#coords and d2>rr then
                        local side=math.sqrt(math.max(0,(radius-1)^2/d2-0.25))
                        consider(x-dy*side,y+dx*side)
                        consider(x+dy*side,y-dx*side)
                    end
                end
            end
        end
    end
    if not bestX then return end
    return ground(Vector(bestX,bestY,origin.z))
end
function Combat.waveSpark(a,pack,minimum)
    local s=spell(a,F)
    if not s or (a.unit.mana or 0)-(A.GetManaCost(s.ref) or 0)<Engine.push.budget(a) then return false end
    local delay=armTime(s.ref)+Combat.point(s)+delayOut()
    if a.ttl>0 and a.ttl<=delay then return false end
    local radius=Combat.sparkRadius(s.ref)
    local reach=math.max(0,Combat.range(s)-8)
    local coords={}
    local lead=math.min(2,delay)*m.readNumber(m.sparkLead,0,100,65)/100
    for _,v in ipairs(pack) do
        if seen(v) and not Combat.guardedBuilding(v) and not (N.IsMagicImmune and N.IsMagicImmune(v)) then
            local p=pos(v)
            local health=Engine.push.forecast(v,delay)
            if health>0 then
                if lead>0 and N.IsRunning(v) and not N.IsAttacking(v) then
                    local future=Combat.predict(a,v,lead,0)
                    if future then
                        local d=math.min(speed(v)*lead,p:Distance2D(future))
                        local q=toward(p,future,d)
                        if clear(p,q) then p=q end
                    end
                end
                if a.pos:Distance2D(p)<=reach+radius then coords[#coords+1]=p end
            end
        end
    end
    local center=Engine.push.sparkCenter(a.pos,coords,reach,radius,minimum)
    return center and castAt(a,s,center,"Спарк") or false
end
function Engine.push.budget(a)
    local reserve=m.readNumber(m.reserve,0,450,100)
    if not m.flexMana() or a.dist>1650 and not (a.tracks and next(a.tracks)) then return reserve end
    if a.budgetAt==now then return a.budget end
    local mana=0
    local q=a.profile.spells(Q) and spell(a,Q)
    if q then mana=A.GetManaCost(q.ref) or 0 end
    local extra,hex,thorn=0,0,0
    for _,id in ipairs(Combat.list(a)) do
        if id=="item_sheepstick" or id==THORN or id=="item_orchid" or id=="item_rod_of_atos" then
            local ab=ready(a,id)
            if ab then
                local cost=A.GetManaCost(ab) or 0
                extra=math.max(extra,cost)
                if id==THORN then thorn=cost elseif id=="item_sheepstick" then hex=cost end
            end
        end
    end
    if m.burst() then extra=math.max(extra,hex+thorn) end
    a.budget,a.budgetAt=math.max(reserve,mana+extra),now
    return a.budget
end
function Engine.push.setLane(a,lane)
    a.pin,a.fixedLane,a.track=lane,lane,lane
    a.fixedMode=lane and lane+2 or nil
    a.route,a.camp,a.objective,a.waveFocus,a.refresh,a.localScan=nil,nil,nil,nil,nil,nil
    a.walk,a.progress,a.landings,a.waveSkip,a.waveDanger,a.reliefScan=nil,nil,nil,nil,nil,nil
end
function Engine.push.pin(a)
    local cursor=Input.GetWorldCursorPos()
    if not cursor then return end
    local site=project(cursor)
    local lane=site.lane
    if lane==a.pin then lane=nil end
    Engine.push.setLane(a,lane)
    if session.telemetry then Combat.history(a,lane and "Линия "..lane or "Маршрут по меню") end
end
function Engine.push.arrive(a,p)
    local gap=a.pos:Distance2D(p)
    local left=math.max(0,gap-a.range+50)
    if left>0 and a.profile.blink() then
        local ab,_,limit=Combat.blinkItem(a)
        if ab then left=math.max(0,left-limit)+100 end
    end
    return left/speed(a.ref)
end
function Engine.push.join(a,u)
    if a~=clone or not m.joinTP() or not m.travel() or not session.explicitCombo
        or a.autofight or a.teleport or Combat.helping(a) or a.dist<1350 or session.manual or session.block
        or a.hurtAt and now-a.hurtAt<1 or a.ttl>0 and a.ttl<5.5 or not Combat.availableEnemy(u)
        or reflect(u) or Combat.waitInvis(a) or a.pos:Distance2D(pos(u))<2900 then return false end
    if a.joinEnemy==u and now<(a.nextJoin or 0) then return false end
    a.joinEnemy,a.nextJoin=u,now+0.22
    local tp=Engine.push.travelItem(a)
    if not tp or (a.unit.mana or 0)<(A.GetManaCost(tp) or 0)+m.readNumber(m.reserve,0,450,100) then return false end
    local q=pos(u)
    local destination=q
    if N.IsRunning(u) and not N.IsChannellingAbility(u) then
        local prediction=Combat.predict(a,u,1.35,0)
        if prediction and q:Distance2D(prediction)<710 and clear(q,prediction) then destination=prediction end
    end
    local walk=Engine.push.arrive(a,destination)
    local channel=a.tpTime
    if walk<channel+m.readNumber(m.tpGain,1,7,2) then return false end
    local best,min=nil,math.huge
    local function consider(v,creep)
        if not alive(v) or not E.IsSameTeam(v,hero.ref) or E.IsDormant(v) or N.IsWaitingToSpawn(v)
            or not creep and E.GetClassName(v)~="C_DOTA_BaseNPC_Tower"
            or creep and (not a.tpBoots or not N.IsLaneCreep(v)) or hp(v)<(creep and 79 or 36) or not Engine.push.survives(a,v,creep) then return end
        local p=pos(v)
        local d=p:Distance2D(destination)
        if d>2025 or p:Distance2D(q)<(creep and 690 or 400) or p:Distance2D(a.pos)<2000
            or p:Distance2D(Combat.enemyWell())<1900 or not Combat.pushPath(p,destination)
            or a.badLanding and now<a.badUntil and p:Distance2D(a.badLanding)<425 then return end
        local eta=channel+math.max(0,d-a.range+50)/speed(a.ref)
        if eta+m.readNumber(m.tpGain,1,7,2)>walk or a.ttl>0 and a.ttl<=eta+1.5 then return end
        local cost=eta+(creep and 0.6 or 0)+(100-hp(v))*0.008
        if cost>=min or Engine.push.inbound(a,p,u) or #(Towers.InRadius(p,980,hero.team,FOE) or {})>0 then return end
        for _,enemy in pairs(near(v,1200)) do if enemy~=u then return end end
        best,min=v,cost
    end
    local towers=Towers.GetAll and Towers.GetAll() or Towers.InRadius(q,2600,hero.team,ALLY)
    for _,tower in pairs(towers or {}) do consider(tower,false) end
    if a.tpBoots or not Towers.GetAll then
        for _,v in pairs(E.GetUnitsInRadius(u,2620,FOE,false,true) or {}) do
            if alive(v) then consider(v,N.IsLaneCreep(v)) end
        end
    end
    if best and Engine.push.castTravel(a,tp,pos(best),project(pos(best)).lane) then
        a.teleport.combo=true
        a.teleport.mode=1
        a.action="ТП к цели"
        return true
    end
    return false
end

function Engine.push.shield(a,tower,remaining)
    local id="item_mjollnir"
    if not m.guardCreep() or not N.GetAttackTarget or not m.clear(id) or a.given and a.given[id]
        or E.GetClassName(tower)~="C_DOTA_BaseNPC_Tower" or remaining<=damage(a,tower)*2
        or not N.IsAttacking(tower) then return false end
    local creep=N.GetAttackTarget(tower)
    if not seen(creep) or not N.IsLaneCreep(creep) or not E.IsSameTeam(creep,a.ref)
        or N.IsWaitingToSpawn(creep) or hp(creep)<45 or has(creep,supportBuff[id]) or has(creep,"modifier_invulnerable") then return false end
    local ab=ready(a,id)
    if not ab or a.pos:Distance2D(pos(creep))>Combat.itemReach(a,ab)
        or (a.unit.mana or 0)-(A.GetManaCost(ab) or 0)<Engine.push.budget(a)
        or Engine.push.forecast(creep,Combat.impactTime(a,creep,id,ab)+0.65)<=attackDamage(tower,creep) then return false end
    if not use(a,ab,creep,"Щит крипу") then return false end
    a.given=a.given or {}
    a.given[id]=true
    a.pending.gift,a.pending.effect=id,supportBuff[id]
    return true
end
function Engine.push.manta(a,pack,victim,siege,jungle)
    a.stage="Engine.push.manta"
    if a~=clone or a.mode~="lane" or jungle or a.dist<=1050 or a.ttl>0 and a.ttl<2
        or not m.clear("item_manta") or m.readNumber(a.profile.manta,1,4,1)==2 or m.readNumber(a.profile.manta,1,4,1)==4
        or (siege and not m.siegeManta()) or (not siege and not m.waveManta())
        or a.mantaAt and now-a.mantaAt<0.24 or Combat.guardedBuilding(victim)
        or a.hurtAt and now-a.hurtAt<0.45 and a.dist<1550 then return false end
    local ab=Combat.mantaReady(a)
    if not ab or (a.unit.mana or 0)-(A.GetManaCost(ab) or 0)<Engine.push.budget(a) then return false end
    if not siege then
        local count=0
        for _,v in ipairs(pack) do
            if seen(v) and N.IsLaneCreep(v) and not Combat.guardedBuilding(v)
                and pos(v):Distance2D(a.pos)<=a.range+230 and Engine.push.forecast(v,0.65)>0 then count=count+1 end
        end
        if count<m.readNumber(m.waveSize,2,6,3) then return false end
    end
    for u,sample in pairs(a.tracks or {}) do
        if seen(u) then
            local eta=Combat.arrival(sample,a.pos,900)
            if eta and eta<2.1 then return false end
        end
    end
    return use(a,ab,nil,"Manta")
end
function Engine.push.support(a,u)
    local boost=0
    for ref,i in pairs(session.images) do
        if not i.manual and alive(ref) and i.target==u and pos(ref):Distance2D(pos(u))<=780 and N.IsAttacking(ref) then
            boost=boost+0.12
        end
    end
    local allies=0
    for _,v in pairs(Combat.heroes()) do
        if v~=hero.ref and v~=a.ref and alive(v) and E.IsSameTeam(v,hero.ref) and not N.IsIllusion(v)
            and N.GetAttackTarget and N.GetAttackTarget(v)==u and N.IsAttacking(v)
            and pos(v):Distance2D(pos(u))<=950 then
            allies=allies+math.min(Combat.power(v,u)*0.45,Combat.power(a.ref,u)*0.55)
        end
    end
    return allies+Combat.power(a.ref,u)*math.min(0.48,boost)
end
function Engine.push.relief(a,tp)
    if not tp or not m.relief() or a.tpMode~=1 or a.strategy==2 or a.teleport
        or a.dist<=1450 or a.pos:Distance2D(Combat.homeWell())<3800 then return false end
    if a.reliefScan==a.refresh then return false end
    a.reliefScan=a.refresh
    local home=Combat.homeWell()
    local best,value=nil,0
    local cost=(a.tpTime or 3.6)*speed(a.ref)
    for _,entry in ipairs(a.destinations or {}) do
        local u=entry.u
        if not entry.creep and alive(u) and pos(u):Distance2D(home)<3950 then
            local p=pos(u)
            local count,nearest=0,math.huge
            for _,v in ipairs(a.waves) do
                if seen(v) and not Combat.guardedBuilding(v) then
                    local d=pos(v):Distance2D(p)
                    if d<1140 then count=count+1 nearest=math.min(nearest,d) end
                end
            end
            local gain=a.pos:Distance2D(p)-cost-2*nearest
            if count>=3 and gain>550 and Engine.push.safeArrival(a,u,false) and Combat.pushPath(a.pos,p) then
                local score=count*500+(100-hp(u))*12+gain*0.18-nearest
                if score>value then best,value=u,score end
            end
        end
    end
    if best and Engine.push.castTravel(a,tp,pos(best),project(pos(best)).lane) then
        a.teleport.relief=true
        return true
    end
    return false
end

function Engine.push.clearPack(a,pack,victim,siege,jungle,lastHit)
    a.stage="Engine.push.clearPack"
    local d=a.pos:Distance2D(pos(victim))
    local remaining=Combat.health(victim)
    if siege and remaining<math.huge and session.hits[victim] then remaining=Engine.push.forecast(victim,Engine.push.attackTime(a,victim,d)-0.05) end
    local lethal=lastHit or d<=a.range and (not siege or m.finishTower()) and remaining<=damage(a,victim)
    if lethal then return attack(a,victim,"Добивание") end
    local intercept=not siege and not jungle and d>a.range and Engine.push.interceptWave(a,victim)
    if intercept then
        if Combat.jump(a,intercept) then return true end
        if d>a.reach then return false end
        if #pack>=3 and a.dist>1050 and m.clear(F) and Combat.waveSpark(a,pack,3) then return true end
    end
    if d<=a.range and (a.ttl>0 and a.ttl<0.85 or a.mantaResume and now<a.mantaResume) then
        return attack(a,victim,siege and "Осада" or jungle and "Лес" or "Волна")
    end
    if d>a.range then
        local p=intercept or pos(victim)
        local gap=a.pos:Distance2D(p)
        local step=math.min(gap,math.max(80,gap-a.range+80))
        return move(a,toward(a.pos,p,step),jungle and "Лес" or "Подход",jungle and "camp" or "wave")
    end
    local pressured=siege and remaining<=damage(a,victim)*2 and m.finishTower()
    if pressured then return attack(a,victim,"Осада") end
    if siege and Engine.push.shield(a,victim,remaining) then return true end
    local function enough(ab) return validRef(ab) and (a.unit.mana or 0)-(A.GetManaCost(ab) or 0)>=Engine.push.budget(a) end
    -- Turn Midas charges into economy before area damage can remove the best target.
    if not siege and m.clear("item_hand_of_midas") then
        local ab=ready(a,"item_hand_of_midas")
        if ab and enough(ab) then
            local best,score=nil,-math.huge
            local reach=Combat.itemReach(a,ab)
            for _,v in ipairs(pack) do
                if seen(v) and (N.IsLaneCreep(v) or neutral(v)) and not Combat.guardedBuilding(v)
                    and not (N.IsAncient and N.IsAncient(v)) and not (N.IsWaitingToSpawn and N.IsWaitingToSpawn(v))
                    and (a.midasVictim~=v or now>=(a.midasUntil or 0))
                    and a.pos:Distance2D(pos(v))<=reach then
                    local left=Engine.push.forecast(v,Combat.impactTime(a,v,"item_hand_of_midas",ab)+0.06)
                    local capacity=Combat.maxHealth(v) or 0
                    if left>0 and capacity>0 then
                        local level=N.GetLevel and N.GetLevel(v) or 0
                        local value=capacity+math.max(0,tonumber(level) or 0)*70
                            -(left<=damage(a,v) and 600 or 0)
                        if value>score then best,score=v,value end
                    end
                end
            end
            if best and use(a,ab,best,"Мидас") then
                a.midasVictim,a.midasUntil=best,now+0.45
                return true
            end
        end
    end
    if Engine.push.manta(a,pack,victim,siege,jungle) then return true end
    local function countInRange(radius)
        local count=0
        for _,v in ipairs(pack) do
            if seen(v) and a.pos:Distance2D(pos(v))<=radius and Engine.push.forecast(v,0.55)>0 then count=count+1 end
        end
        return count
    end
    for _,id in ipairs(m.clear()) do
        if id==W and (siege or #pack>=5 and countInRange(a.range)>=5) then
            local ab=Combat.ability(a.unit,W)
            if ab and enough(ab) and field(a) then return true end
        elseif id==F and not siege and #pack>=3 then
            if Combat.waveSpark(a,pack,2) then return true end
        elseif id=="item_shivas_guard" and #pack>=4 and countInRange(650)>=4 or id=="item_demonicon" and siege then
            local ab=ready(a,id)
            if ab and enough(ab) and use(a,ab,nil,"Зачистка") then return true end
        end
    end
    return attack(a,victim,siege and "Осада" or jungle and "Лес" or "Волна")
end
local function campCenters()
    if session.camps and now<session.campsUntil then return session.camps end
    local points={}
    if Camps and Camps.GetAll then
        for _,id in pairs(Camps.GetAll() or {}) do
            local p=pos(id)
            local box=Camp and Camp.GetCampBox and Camp.GetCampBox(id)
            if p and box and box.min and box.max then
                local lo,hi=box.min,box.max
                local x,y=(lo.x+hi.x)/2,(lo.y+hi.y)/2
                if lo.x<=0 and hi.x>=0 and lo.y<=0 and hi.y>=0 and
                    (math.abs(p.x)>hi.x-lo.x+500 or math.abs(p.y)>hi.y-lo.y+500) then x,y=p.x+x,p.y+y end
                p=ground(Vector(x,y,p.z))
            end
            if p and not (Camp and Camp.IsKnownClear and Camp.IsKnownClear(id)) then points[#points+1]=p end
        end
    end
    session.camps,session.campsUntil=points,now+1.5
    return points
end
function Engine.push.waveETA(a)
    local u=a.objective
    if not u or not seen(u) or not N.IsLaneCreep(u) or Combat.guardedBuilding(u) then return end
    local p=pos(u)
    local d=a.pos:Distance2D(p)
    if d>3000 or Combat.waveBlocked(a,p) or Combat.defended(a,u,p)
        or creepHealth(a,u,d)<=0 then return end
    return math.max(0,d-a.range)/speed(a.ref),p
end
function Engine.push.forest(a,goal,nearby,leash)
    a.stage="Engine.push.forest"
    if (not leash and (not m.forest() or a.dist<1120)) or (a.ttl>0 and a.ttl<0.32) then
        a.camp=nil
        return false
    end
    local direct=a.pos:Distance2D(goal)
    local waveETA,wavePoint
    if not leash and m.waveBudget() then waveETA,wavePoint=Engine.push.waveETA(a) end
    local monsters,found={},{}
    local function add(u)
        if found[u] then return end
        found[u]=true
        if neutral(u) and a.pos:Distance2D(pos(u))<1900 then
            monsters[#monsters+1]=u
        end
    end
    for _,u in ipairs(a.monsters) do add(u) end
    if nearby then for _,u in pairs(nearby) do add(u) end end
    if not leash and a.localUnits then
        for _,u in pairs(a.localUnits) do add(u) end
    end
    local function hazard(p)
        if leash then
            if p:Distance2D(goal)>leash then return true end
            for _,v in ipairs(main.enemies) do if p:Distance2D(pos(v))<950 then return true end end
        end
        for _,v in ipairs(a.enemies) do if p:Distance2D(pos(v))<950 then return true end end
        return false
    end
    local function rank(p,scout)
        local d=a.pos:Distance2D(p)
        if waveETA and waveETA<=6.5 then
            local step=math.max(0,d-a.range+85)
            local path=toward(a.pos,p,step)
            local detour=math.max(0,(step+math.max(0,path:Distance2D(wavePoint)-a.range))/speed(a.ref)-waveETA)
            -- Estimate one kill, not the whole camp: reassess after every hit and abandon on wave arrival.
            local clearTime=scout and 2.4 or math.huge
            if not scout then
                local interval=math.max(0.10,N.GetSecondsPerAttack and N.GetSecondsPerAttack(a.ref,false) or 1)
                for _,v in ipairs(monsters) do
                    if pos(v):Distance2D(p)<610 then
                        local hits=math.max(1,math.ceil(Combat.health(v)/math.max(1,damage(a,v))))
                        clearTime=math.min(clearTime,0.3+(hits-1)*interval)
                    end
                end
            end
            local shared=detour+clearTime
            if shared>math.min(2.4,math.max(0.65,waveETA*0.45)) or
                a.ttl>0 and waveETA+shared+0.65>a.ttl then return math.huge end
        end
        if a.unreachable and now<a.unreachable.untilTime and p:Distance2D(a.unreachable.p)<510 then return math.huge end
        local reach=scout and 120 or math.max(0,a.range-85)
        local walk=math.max(0,d-reach)
        local extra=leash and 0 or walk+toward(a.pos,p,walk):Distance2D(goal)-direct
        if hazard(p) or d>1850 or not leash and extra>m.readNumber(m.extra,150,1800,950) or
            a.ttl>0 and walk/speed(a.ref)+(scout and 2.4 or d<=a.range and 0.32 or 1.1)>a.ttl then return math.huge end
        if scout then
            for i=#session.skipped,1,-1 do
                local last=session.skipped[i]
                if now>=last.expires then table.remove(session.skipped,i)
                elseif p:Distance2D(last.p)<520 then return math.huge end
            end
            if d<125 then return math.huge end
        end
        return leash and d or extra+0.38*d
    end
    local c=a.camp
    if c and (hazard(c.p) or (not c.scout or a.pos:Distance2D(c.p)>125) and rank(c.p,c.scout)==math.huge) then
        a.camp,c=nil,nil
    end
    if not c or c.scout then
        local best,min=nil,math.huge
        for _,v in ipairs(monsters) do
            local p=pos(v)
            local score=rank(p,false)
            if score<min then min,best=score,p end
        end
        if best then
            c={p=Combat.snapshot(best)}
        elseif not c and (leash or not a.objective or direct>1500) then
            for _,p in ipairs(campCenters()) do
                local score=rank(p,true)
                if score<min then best,min=p,score end
            end
            if best then c={p=best,scout=true} end
        end
        a.camp=c
    end
    if not c then return false end
    local pack,best,min={},nil,math.huge
    for _,u in ipairs(monsters) do
        local p=pos(u)
        local dist=a.pos:Distance2D(p)
        if (p:Distance2D(c.p)<610 or u==c.target and p:Distance2D(c.p)<850)
            and not hazard(p) and (dist>a.range or Combat.canAttack(a.ref,u)) then
            pack[#pack+1]=u
            local lethal=dist<=a.range and Combat.health(u)<=damage(a,u)
            local score=Combat.health(u)+math.max(0,dist-a.range)*4-(u==c.target and 250 or 0)-(lethal and 3000 or 0)
            if score<min then best,min=u,score end
        end
    end
    local d=a.pos:Distance2D(c.p)
    if best then
        local left=a.pos:Distance2D(pos(best))
        if c.target~=best or not c.last or Combat.health(best)<c.last or left<c.distance-35 then
            c.progress,c.distance,c.last=now,left,Combat.health(best)
        end
        c.target=best
        if now-c.progress<math.max(2.4,2*(N.GetSecondsPerAttack and N.GetSecondsPerAttack(a.ref,false) or 1)) then
            return Engine.push.clearPack(a,pack,best,false,true)
        end
        a.unreachable={p=c.p,untilTime=now+3}
    elseif c.scout and d>125 then
        if not c.closest or d<c.closest-30 then c.closest,c.progress=d,now end
        if now-c.progress<1.35 then return move(a,c.p,"Разведка","camp") end
    elseif not c.scout and d>190 and not c.checked and (not c.target or alive(c.target)) then
        c.checked,c.scout,c.target=true,true,nil
        c.progress,c.closest=now,d
        return move(a,c.p,"Лес","camp")
    end
    local nextSpawn=12
    if GameRules and GameRules.GetDOTATime then
        local clock=GameRules.GetDOTATime(false,false)
        if clock and clock>=0 then nextSpawn=math.max(0.35,60-clock%60+0.15) end
    end
    session.skipped[#session.skipped+1]={p=c.p,expires=now+nextSpawn}
    a.camp=nil
    return false
end
function Combat.availableEnemy(u)
    return safeTarget(u) and N.IsKillable(u) and not has(u,"modifier_invulnerable")
        and not has(u,"modifier_manta_phase") and not has(u,"modifier_item_manta_phase")
end
function Combat.physical(src,u)
    local f=rules.predict_physic_damage or Data.helpers and Data.helpers.predict_physic_damage
    if not f or not N.GetMinDamage or not N.GetBonusDamage then return attackDamage(src,u) end
    local cache=session.estimates
    if not cache or now>=session.estimateUntil then
        cache={}
        session.estimates,session.estimateUntil=cache,now+0.1
    end
    local row=cache[src]
    if not row then row={} cache[src]=row end
    if row[u]~=nil then return row[u] end
    local base=(N.GetMinDamage(src) or 0)+(N.GetBonusDamage(src) or 0)
    local value=f(u,src,base,0,0,false,false,false)
    if type(value)~="number" or value~=value then
        value=attackDamage(src,u)
    end
    row[u]=math.max(0,value)
    return row[u]
end
function Combat.power(u,other)
    local period=N.GetSecondsPerAttack and N.GetSecondsPerAttack(u,false) or 1
    local rate=math.max(1,Combat.physical(u,other))/math.max(0.2,period or 1)
    local n=Combat.readHealth(u)
    if not n then return E.IsSameTeam(u,hero.ref) and 0 or math.huge end
    return math.max(1,n)*rate
end
function Combat.atWave(a,p)
    if not a.waveCheck or now>=a.waveCheck or a.waveOrigin:Distance2D(a.pos)>275 then
        local list,found={},{}
        local function collect(units)
            for _,unit in pairs(units or {}) do
                if not found[unit] and seen(unit) and N.IsLaneCreep(unit) and not N.IsWaitingToSpawn(unit) then
                    found[unit]=true
                    list[#list+1]=unit
                end
            end
        end
        collect(E.GetUnitsInRadius(a.ref,1900,FOE,false))
        collect(E.GetUnitsInRadius(a.ref,1900,ALLY,false))
        if #list==0 and NPCs and NPCs.InRadius then collect(NPCs.InRadius(a.pos,1900,hero.team,Enum.TeamType.TEAM_BOTH or FOE)) end
        a.waveCheck,a.waveOrigin,a.fightCreeps=now+(session.fastWave and 0.075 or 0.15),Combat.snapshot(a.pos),list
    end
    for _,v in ipairs(a.fightCreeps) do
        if seen(v) and pos(v):Distance2D(p)<=650 then return true end
    end
    return false
end
function Combat.pushDecision(a,reason)
    if not session.telemetry or a.decision==reason then return end
    a.decision=reason
    Combat.history(a,reason)
end
function Combat.chaseETA(a,u,d,reach)
    local gap=math.max(0,d-reach)
    if gap<=0 then return 0 end
    local rate=speed(a.ref)
    local normal=gap/rate
    if not m.smartETA() or not N.IsRunning(u) or N.IsChannellingAbility(u) then return normal end
    local sample=a.motion and a.motion.u==u and a.motion or a.tracks and a.tracks[u]
    if not sample or not sample.vx or now-sample.at>0.17 or sample.turnUntil and now<sample.turnUntil then return normal end
    local p=pos(u)
    local sep=math.max(1,a.pos:Distance2D(p))
    local away=((p.x-a.pos.x)*sample.vx+(p.y-a.pos.y)*sample.vy)/sep
    local certainty=sample.confidence or 0.5
    away=away*(0.65+0.35*certainty)
    local held=math.max(0,Combat.heldTime(u))
    if normal<=held then return normal end
    local remaining=math.max(0,gap-rate*held)
    -- Avoid infinite estimates or treating an obviously faster fleeing target as close.
    local gain=math.max(42,rate-away)
    return math.min(18,held+remaining/gain)
end
function Combat.finishTime(a,u,d)
    local hit=Combat.physical(a.ref,u)
    if hit<=0 then return math.huge end
    local hp=Combat.readHealth(u)
    if not hp then return math.huge end
    local walk=Combat.chaseETA(a,u,d,a.range)
    if a==clone and d>(a.reach or a.range) and d<=Engine.duo.reach(a) then walk=0.16+delayOut() end
    local cycle=math.max(0.2,N.GetSecondsPerAttack and N.GetSecondsPerAttack(a.ref,false) or 1)
    local swing=N.GetAttackAnimationTime and N.GetAttackAnimationTime(a.ref) or 0.3
    local flight=N.GetAttackProjectileSpeed and N.GetAttackProjectileSpeed(a.ref) or 0
    local first=math.max(walk,(a.nextAttack or now)-now)+swing+delayOut()+math.min(d,a.range)/(flight>0 and flight or 900)
    local future={}
    for _,s in ipairs(session.shots) do
        if s.target==u and s.land>now and type(s.damage)=="number" and s.damage>0 then
            if s.land<=now+first then hp=hp-s.damage
            elseif m.smartETA() then future[#future+1]=s end
        end
    end
    if hp<=0 then return 0 end
    local finish=first+math.max(0,math.ceil(hp/hit)-1)*cycle
    if #future>1 then table.sort(future,function(a,b)return a.land<b.land end) end
    -- Re-evaluate only impacts scheduled before the current lethal strike.
    for _,s in ipairs(future) do
        if s.land>now+finish then break end
        hp=hp-s.damage
        finish=math.max(s.land-now,first+math.max(0,math.ceil(hp/hit)-1)*cycle)
        if hp<=0 then break end
    end
    return finish
end
function Combat.arrival(sample,point,r)
    local age=now-sample.at
    if not sample.vx or age>0.14 or sample.turnUntil and now<sample.turnUntil then return end
    local dx,dy=point.x-sample.x-sample.vx*math.max(0,age),point.y-sample.y-sample.vy*math.max(0,age)
    local d2=dx*dx+dy*dy
    if d2<=r*r then return 0 end
    local v2=sample.vx^2+sample.vy^2
    local dot=dx*sample.vx+dy*sample.vy
    if v2<80^2 or dot<=0 or dot*dot<0.54*d2*v2 then return end
    local det=dot*dot-v2*(d2-r*r)
    if det>=0 then return math.max(0,(dot-math.sqrt(det))/v2) end
end
function Combat.encounter(a,continueFight)
    local best,min,count,pressure,blocked=nil,math.huge,0,0,nil
    local current=volley(a)
    local candidates={}
    local finishTime
    if current and Combat.availableEnemy(current) and not reflect(current) then return current end
    for _,u in ipairs(a.enemies) do
        if Combat.availableEnemy(u) then
            local p=pos(u)
            local d=a.pos:Distance2D(p)
            candidates[#candidates+1]=u
            local wave=not continueFight and Combat.atWave(a,p)
            local limit=(continueFight or wave) and 1650 or u==a.target and 1400 or math.max(a.range+250,1200)
            if d<=limit then
                local shield=reflect(u) or has(u,"modifier_item_aeon_disk_buff")
                local skip=a.ignored==u and now<a.ignoreUntil and d>a.range and not N.IsChannellingAbility(u)
                if shield then blocked=blocked or u
                elseif (continueFight or not skip) and d<=Engine.duo.reach(a) and (d<=a.range or Combat.pushPath(a.pos,p)) then
                    local eta=Combat.finishTime(a,u,d)
                    local cost=Combat.score(a,u,d)+math.min(720,eta*65)
                    if eta==0 and not N.IsChannellingAbility(u) then cost=cost+5100 end
                    if has(u,"modifier_ghost_state") or has(u,"modifier_item_ethereal_blade_ethereal")
                        or N.IsAttackImmune and N.IsAttackImmune(u) then cost=cost+285 end
                    if a.ttl>0 and eta>a.ttl and d>a.range then cost=cost+240 end
                    if wave then cost=cost-145 end
                    if u==a.target then cost=cost-185 end
                    if cost<min then min,best,finishTime=cost,u,eta end
                end
            end
        end
    end
    if continueFight then return best or (blocked and reflect(blocked) and blocked or nil) end
    if not best then
        Combat.pushDecision(a,blocked and "Защита цели" or "Нет доступной цели")
        return
    end
    local p=pos(best)
    local dist=a.pos:Distance2D(p)
    local landing=dist<=a.range and a.pos or toward(a.pos,p,dist-a.range*0.87)
    local group={}
    for _,u in ipairs(candidates) do
        local q=pos(u)
        local gap=math.min(q:Distance2D(a.pos),q:Distance2D(landing))
        local r=rules.get_attack_range and rules.get_attack_range(u) or 600
        if u==best or gap<=math.max(1120,r+360) or p:Distance2D(q)<720 then
            count=count+1
            group[u]=math.max(0.52,1-math.max(0,gap-r-160)/1550)
        end
    end
    local horizon=math.min(2.4,finishTime,a.ttl>0 and a.ttl or math.huge)
    if a.tracks and horizon>0.2 then
        for u,sample in pairs(a.tracks) do
            if not group[u] and sample.vx and Combat.availableEnemy(u) then
                local r=math.max(420,(rules.get_attack_range and rules.get_attack_range(u) or 600)+110)
                local eta=Combat.arrival(sample,landing,r)
                if eta and eta<horizon then
                    group[u]=1-0.55*eta/horizon
                    count=count+1
                    a.incoming=(a.incoming or 0)+1
                end
            end
        end
    end
    a.pushCount=count
    if count==1 then
        local finishing=m.group() and a.pairUntil and now<a.pairUntil and a.pairMembers and a.pairMembers[best] and dist<=a.range+120
        if finishing then a.pairUntil=now+0.85 end
        if not (m.fight() or finishing) then Combat.pushDecision(a,"Дуэль отключена") return end
        Combat.pushDecision(a,"Дуэль")
        return best
    end
    if count<2 or not m.group() then Combat.pushDecision(a,"Бой с группой отключён") return end
    local fightWindow=math.max(0.55,math.min(4.0,finishTime,a.ttl>0 and a.ttl or 4.0))
    for u,weight in pairs(group) do
        local hard=Combat.hardDuration(u)
        if hard>0.15 then
            weight=weight*(1-0.78*math.min(1,hard/fightWindow))
        elseif (N.IsDisarmed and N.IsDisarmed(u)) or has(u,"modifier_ghost_state") or has(u,"modifier_item_ethereal_blade_ethereal") then
            weight=weight*0.72
        elseif Combat.heldTime(u)>0.45 then
            local r=rules.get_attack_range and rules.get_attack_range(u) or 600
            local gap=math.min(pos(u):Distance2D(a.pos),pos(u):Distance2D(landing))
            -- Root alone does not prevent an enemy already in attack range from fighting.
            if gap>r+80 then weight=weight*0.8 end
        end
        pressure=pressure+Combat.power(u,a.ref)*weight
    end
    local strength=Combat.power(a.ref,best)+Engine.push.support(a,best)
    if alive(main.ref) and main.pos:Distance2D(p)<=main.range and Combat.canAttack(main.ref,best) then
        strength=strength+Combat.power(main.ref,best)*0.7
    end
    if not protected(best) and (Combat.controlTime(a,best,"item_sheepstick")<math.huge
        or Combat.controlTime(a,best,THORN)<math.huge) then strength=strength*1.35 end
    if a.target==best then strength=strength*1.15 end
    local finish=dist<=a.range and Combat.health(best)<=Combat.physical(a.ref,best) and Combat.canAttack(a.ref,best)
    local window=math.min(1.45,a.ttl>0 and a.ttl or 1.45)
    local exposed=finishTime>0 and finishTime<=window and dist<=a.range and hp(a.ref)>45
        and not protected(best) and not a.incoming and strength>=pressure*0.52
    if strength>=pressure or exposed or (hp(a.ref)>30 and finish) then
        a.pairUntil,a.pairMembers=now+0.85,group
        if session.telemetry then Combat.pushDecision(a,"Бой против "..count) end
        return best
    end
    Combat.pushDecision(a,a.incoming and "Подходит подкрепление" or "Группа сильнее")
end
function Combat.clearResponse(a)
    a.counter,a.attackers,a.canRespond=nil,nil,nil
end
function Combat.hitBy(u)
    local a=clone
    if not u or not a.canRespond or not m.retaliate() or session.manual or session.block then return end
    if not validRef(u) or E.IsNPC and not E.IsNPC(u) then return end
    if not hostile(u) or not a.pos or a.pos:Distance2D(pos(u))>m.readNumber(m.retaliateRange,500,1650,1200) then return end
    if N.IsHero then
        if not N.IsHero(u) then return end
    else
        local known=false
        for _,v in ipairs(a.enemies or {}) do if v==u then known=true break end end
        if not known then return end
    end
    local attackers=a.attackers or {}
    a.attackers=attackers
    local entry=attackers[u]
    if not entry then entry={u=u} attackers[u]=entry end
    entry.at=Data.curtime
end
function Combat.counterTarget(a,pushing)
    if a.hit and N.GetAttackTarget then
        for _,u in ipairs(a.enemies) do
            if N.IsAttacking(u) and N.GetAttackTarget(u)==a.ref then Combat.hitBy(u) end
        end
    end
    local list=a.attackers
    if not list then return end
    local old=a.counter
    local weak=pushing and m.weakAttacker()
    local period,run
    if weak then
        period=math.max(0.2,N.GetSecondsPerAttack and N.GetSecondsPerAttack(a.ref,false) or 1)
        run=speed(a.ref)
    end
    local limit=math.min(m.readNumber(m.retaliateRange,500,1650,1200),Engine.duo.reach(a))
    local best,min,held=nil,math.huge,nil
    for u,h in pairs(list) do
        if now-h.at>2.8 or not alive(u) then list[u]=nil
        elseif Combat.availableEnemy(u) and not reflect(u) and not has(u,"modifier_item_aeon_disk_buff") then
            local p=pos(u)
            local d=a.pos:Distance2D(p)
            if d>limit or not Combat.pushPath(a.pos,p) then list[u]=nil
            else
                local cost=now-h.at
                h.finish=false
                if weak then
                    local hit=Combat.physical(a.ref,u)
                    local health=Combat.health(u)
                    local walk=math.max(0,d-a.range)/run
                    local swings=health/math.max(1,hit)
                    h.finish=health<=hit and d<=a.range and Combat.canAttack(a.ref,u)
                    cost=swings*period+walk+cost*0.35
                    if h.finish then cost=cost-4 end
                end
                h.cost=cost
                if h==old then held=h end
                if cost<min or cost==min and (h==old or best and h.at>best.at) then best,min=h,cost end
            end
        end
    end
    if held and best~=held then
        local age=now-held.since
        local margin=weak and math.max(0.35,held.cost*(age<0.45 and 0.26 or 0.08)) or 0
        if held.finish or volley(a)==held.u or Engine.duo.windingUp(a,held.u,a.pos:Distance2D(pos(held.u)))
            or not best.finish and (weak and held.cost-min<=margin or not weak and age<0.45) then best=held end
    end
    if not next(list) then a.attackers=nil end
    if best and best~=old then best.since=now end
    a.counter=best
    if not best then return end
    a.ignored,a.pursuit=nil,nil
    return best.u
end
function Engine.push.duelTarget(a)
    if a.pairUntil and now>=a.pairUntil then a.pairUntil,a.pairMembers=nil,nil end
    if #a.enemies==0 and not a.volley or not m.fight() and (not m.group() or #a.enemies<2 and not a.pairUntil and not (a.tracks and next(a.tracks))) then
        if #a.enemies==0 then a.decision=nil
        else Combat.pushDecision(a,not m.group() and "Автобой отключён" or "Дуэль отключена") end
        a.pursuit=nil
        return
    end
    local target=Combat.encounter(a,false)
    if not target then a.pursuit=nil return end
    local d=a.pos:Distance2D(pos(target))
    if a.volley or d<=a.range then
        a.pursuit,a.ignored=nil,nil
        return target
    end
    if d>Engine.duo.reach(a) then return end
    if a.ignored==target and now<a.ignoreUntil and not N.IsChannellingAbility(target) then return end
    local t=a.pursuit
    if not t or t.u~=target or now-t.last>0.6 then
        t={u=target,start=now,progress=now,gap=d}
        a.pursuit=t
    elseif d<t.gap-35 then
        t.gap,t.progress=d,now
    end
    t.last=now
    if a.teleport or N.IsChannellingAbility(a.ref) or a.pending and now<a.pending.untilTime then
        t.progress=now
    end
    if now-t.progress>1.15 or now-t.start>4.5 and now-t.progress>0.6 then
        if not N.IsChannellingAbility(target) and not a.pending and not N.IsChannellingAbility(a.ref) then
            Combat.pushDecision(a,"Не удаётся догнать")
            a.ignored,a.ignoreUntil,a.pursuit=target,now+2.5,nil
            return
        end
    end
    return target
end
local function projectileArrival(p)
    local t=Data.curtime
    local arrival=tonumber(p.maxImpactTime)
    if arrival and arrival>t and arrival<t+3 then return arrival end
    if arrival then
        local remaining=arrival-Combat.clock(t)
        if remaining>0 and remaining<3 then return t+remaining end
    end
    local v=tonumber(p.moveSpeed) or tonumber(p.speed)
    if not v or v<=0 then v=N.GetAttackProjectileSpeed and N.GetAttackProjectileSpeed(p.source) end
    if v and v>0 then return t+pos(p.source):Distance2D(pos(p.target))/v end
end
local function rememberShot(p)
    local u,src=p.target,p.source
    if not alive(clone.ref) or not seen(u) or not alive(src) then return end
    local ally=E.IsSameTeam(u,hero.ref)
    if ally then
        local shield=m.guardCreep() and m.shots() and N.IsLaneCreep(u) and clone.mode=="lane"
            and pos(clone.ref):Distance2D(pos(u))<1400
        if not (m.travel() or shield) or not N.IsLaneCreep(u) and E.GetClassName(u)~="C_DOTA_BaseNPC_Tower"
            or E.IsSameTeam(src,hero.ref) or has(u,"modifier_fountain_glyph") then return end
    elseif clone.mode~="lane" or not m.shots() or not (N.IsLaneCreep(u) or buildings[E.GetClassName(u)])
        or not E.IsSameTeam(src,hero.ref) or pos(clone.ref):Distance2D(pos(u))>1850 then return end
    if N.IsIllusion(src) then return end
    local arrival=projectileArrival(p)
    if not arrival or arrival<=Data.curtime or arrival>Data.curtime+3 then return end
    local hit=attackDamage(src,u)
    if hit<=0 then return end
    local list=session.hits[u] or {}
    session.hits[u]=list
    if #list>=24 then table.remove(list,1) end
    list[#list+1]={source=src,land=arrival,hit=hit}
    return arrival
end
function Combat.routeScan(a,tp,mode)
    local style=m.readNumber(m.landing,1,3,1)
    local force=a.tpReady~=tp or a.tpMode~=mode or a.landingStyle~=style or a.hadBoots~=a.tpBoots
    a.landingStyle,a.hadBoots=style,a.tpBoots
    a.tpReady,a.tpMode=tp,mode
    local old=a.refresh
    scan(a,force)
    if old~=a.refresh or force then a.route,a.landings=nil,nil end
end
function Engine.push.planRoute(a,tp,mode)
    a.stage="Engine.push.planRoute"
    if not a.route or not a.objective and a.pos:Distance2D(a.route)<550
        or a.objective and not seen(a.objective) then
        a.route=Engine.push.routeGoal(a)
        a.landings=nil
        if tp and mode==1 then Engine.push.rankTravel(a)
        elseif tp and mode>2 then Engine.push.rankLane(a,mode-2) end
    end
end

function Combat.waveBlocked(a,p)
    local skip=a.waveSkip
    return skip and now<skip.untilTime and p:Distance2D(skip.p)<440
end
function Combat.waveInterceptRisk(a,p)
    if not m.waveRisk() or not a.pos or not a.range or not validRef(a.ref) or not a.tracks or not next(a.tracks) then return false end
    local walk=math.max(0,a.pos:Distance2D(p)-a.range)/speed(a.ref)
    if walk<0.7 then return false end
    local horizon=math.min(3.2,walk+0.65)
    for u,sample in pairs(a.tracks or {}) do
        if seen(u) then
            local eta=Combat.arrival(sample,p,850)
            if eta and eta<=horizon then return true end
        end
    end
    return false
end
function Combat.defended(a,u,p)
    local cached=a.waveDanger
    if cached and now<cached.untilTime and p:Distance2D(cached.p)<120 then return cached.blocked end
    local blocked=near(u,950,true) or Combat.waveInterceptRisk(a,p)
    a.waveDanger={p=Vector(p.x,p.y,p.z),untilTime=now+0.12,blocked=blocked}
    return blocked
end
function Combat.baseHold(a,label)
    a.camp,a.route,a.objective,a.waveFocus,a.waveEdge,a.walk=nil,nil,nil,nil,nil,nil
    return stop(a,label,true)
end
-- Convert a confirmed target death to an objective instead of restarting a distant chase.
-- This is an intent, not an independent order: normal attack/cast scheduling remains in control.
function Engine.push.conversionWindow(a,push,eligible)
    if not push or not eligible or not m.convert() or not m.siege()
        or m.readNumber(m.priority,1,3,1)==3 then
        a.convertUntil,a.convertTarget=nil,nil
        return
    end
    local target=a.target
    if a.mode=="battle" and target and validRef(target) and E.IsAlive(target)==false
        and not E.IsDormant(target) then
        a.convertUntil=now+5
        a.convertTarget=nil
    elseif a.convertUntil and now>=a.convertUntil then
        a.convertUntil,a.convertTarget=nil,nil
    end
end
function Engine.push.conversion(a,duel)
    a.convertTarget=nil
    if not a.convertUntil or now>=a.convertUntil or not m.convert() or not m.siege()
        or m.readNumber(m.priority,1,3,1)==3 or a.ttl>0 and a.ttl<1.6
        or a.dist<=math.max(a.range+180,850) or a.hurtAt and now-a.hurtAt<0.65
        or duel and (N.IsChannellingAbility(duel) or a.pos:Distance2D(pos(duel))<=a.range+220) then return end
    local best,min=nil,math.huge
    for _,u in ipairs(a.towers or {}) do
        if seen(u) and not Combat.guardedBuilding(u) then
            local p=pos(u)
            local d=a.pos:Distance2D(p)
            local lane=a.pin or a.fixedLane
            local attackAt=Engine.push.attackTime(a,u,d)
            if d<=math.min(a.range+480,a.reach or a.range+480)
                and (not lane or project(p,lane).lane==lane)
                and (a.ttl<=0 or attackAt+0.25<a.ttl)
                and (d<=a.range and Combat.canAttack(a.ref,u) or d>a.range and Combat.pushPath(a.pos,toward(p,a.pos,a.range-65)))
                and not near(u,850,true) and Engine.push.forecast(u,attackAt-0.05)>0 then
                local approaching=false
                for enemy,sample in pairs(a.tracks or {}) do
                    if seen(enemy) then
                        local eta=Combat.arrival(sample,p,850)
                        if eta and eta<=math.min(2.4,attackAt+0.5) then approaching=true break end
                    end
                end
                -- Do not turn a won fight into a blind tower dive: require a live allied
                -- creep tanking or close enough to absorb tower pressure, or a one-hit finish.
                local cover=false
                local tank=N.GetAttackTarget and N.GetAttackTarget(u)
                if tank and alive(tank) and E.IsSameTeam(tank,a.ref) and tank~=a.ref then cover=true end
                if not cover then
                    for _,v in pairs(E.GetUnitsInRadius(a.ref,1500,ALLY,false) or {}) do
                        if alive(v) and E.IsSameTeam(v,a.ref) and N.IsLaneCreep(v)
                            and pos(v):Distance2D(p)<=825 and (Combat.readHealth(v) or 0)>0 then cover=true break end
                    end
                end
                local finish=d<=a.range and Engine.push.forecast(u,attackAt-0.05)<=damage(a,u)
                local rank=d-(finish and 350 or 0)-(a.orders.target==u and 150 or 0)
                if not approaching and (cover or finish) and rank<min then best,min=u,rank end
            end
        end
    end
    a.convertTarget=best
    return best
end
function Engine.push.lane(a)
    a.stage="Engine.push.lane"
    local well=Combat.enemyWell()
    local depth=a.pos:Distance2D(well)
    if session.fastWave and a.waveFocus and not alive(a.waveFocus) then
        a.waveFocus,a.localScan,a.waveSample,a.waveEdge=nil,nil,nil,nil
        if a.objective and not alive(a.objective) then a.refresh,a.route,a.objective=nil,nil,nil end
    end
    if depth<1450 then
        a.route,a.camp,a.objective=nil,nil,nil
        local exit=toward(well,depth>50 and a.pos or Combat.homeWell(),1750)
        return move(a,exit,"К линии")
    end
    local tp,mode=Engine.push.travelItem(a),a.pin and a.pin+2 or m.readNumber(m.tpMode,1,6,1)
    if a.pin then
        a.track,a.fixedLane,a.fixedMode=a.pin,a.pin,mode
    elseif a.fixedLane and (not m.travel() or a.fixedMode~=mode) then
        a.fixedLane,a.track,a.route,a.objective=nil,nil,nil,nil
    end
    local planned=tp and mode~=1
    local scanned=planned or depth<3800 or tp and m.relief()
    if scanned then Combat.routeScan(a,tp,mode) end
    local current=a.orders.target
    if current and seen(current) and (N.IsLaneCreep(current) or m.siege() and buildings[E.GetClassName(current)])
        and not Combat.guardedBuilding(current) and N.IsAttacking(a.ref)
        and Engine.duo.windingUp(a,current,a.pos:Distance2D(pos(current))) and Combat.canAttack(a.ref,current)
        and creepHealth(a,current,a.pos:Distance2D(pos(current)))>0 then return true end
    if planned then
        Engine.push.planRoute(a,tp,mode)
        if Engine.push.requestedTravel(a,tp) then return true end
    end
    local best,score,building,buildingScore=nil,math.huge,nil,math.huge
    local pack,checked={},{}
    local siege,fortified,ancient=m.siege(),false,nil
    local close=a.range+480
    local limit=math.max(1850,close)
    local reachable=math.min(limit,a.reach or attackReach(a))
    local blinkReach=reachable
    if reachable<limit and a.ttl>=0.95 and a.closeEnemies==0 and m.blinkPush()
        and FogOfWar and FogOfWar.IsPointVisible then
        local ab,_,range=Combat.blinkItem(a)
        if ab then blinkReach=math.min(limit,math.max(reachable,range+a.range-40)) end
    end
    local bestKill=false
    local anchor=a.camp and a.camp.p or a.waveEdge
    local function consider(u)
        if not u or checked[u] then return end
        checked[u]=true
        if not seen(u) or E.IsSameTeam(u,hero.ref) or N.IsWaitingToSpawn(u) then return end
        local creep=N.IsLaneCreep(u)
        if creep and Combat.guardedBuilding(u) then return end
        local throne=not creep and Combat.baseUnit(u)
        if not creep and not throne and not buildings[E.GetClassName(u)] then return end
        local p=pos(u)
        local d=a.pos:Distance2D(p)
        if d>limit then return end
        if throne then session.ancient,session.thronePoint=u,Vector(p.x,p.y,p.z) end
        if not creep then
            if m.shots() and session.hits[u] and Engine.push.forecast(u,Engine.push.attackTime(a,u,d)-0.05)<=0 then
                if throne then fortified=true end
                return
            end
            if Combat.guardedBuilding(u) then
                if throne or d<=close or has(u,"modifier_fountain_glyph") then fortified=true end
                return
            end
            if throne then
                if siege and (d>a.range or Combat.canAttack(a.ref,u)) then ancient=u else fortified=true end
                return
            end
            if not siege then return end
        end
        if a.pin and depth>3800 and project(p,a.pin).lane~=a.pin then return end
        if d>reachable and (not creep or d<1100 or d>blinkReach) or a.fixedLane and (creep or depth>3800) and d>a.range and project(p,a.fixedLane).lane~=a.fixedLane then return end
        if creep then
            if d>a.range and (not Combat.pushPath(a.pos,p) or Combat.waveBlocked(a,p)) then return end
            if d>close then
                if not session.fastWave and d>1600 and d<=reachable and a.waveFocus~=u and (not anchor or anchor:Distance2D(p)>900) then return end
                if bestKill then return end
            elseif d<=a.range and not Combat.canAttack(a.ref,u) then return end
            local health=creepHealth(a,u,d)
            if health<=0 then return end
            local kill=d<=a.range and health<=damage(a,u)
            local rank=health+math.max(0,d-a.range)*5-(kill and 3000 or 0)+(d>a.range and 900 or 0)
                -((current==u or a.waveFocus==u) and 160 or 0)-(N.IsRanged(u) and 55 or 0)
            if d<=close or d<=1600 and Combat.ability(a.unit,F) then pack[#pack+1]=u end
            if rank<score and (d<=close or not Combat.defended(a,u,p)) then best,score,bestKill=u,rank,kill end
        elseif d<=close or depth<3800 and E.GetClassName(u)=="C_DOTA_BaseNPC_Tower" then
            if d>a.range and not Combat.pushPath(a.pos,toward(p,a.pos,a.range-65)) then return end
            if d<=a.range and not Combat.canAttack(a.ref,u) then fortified=true return end
            local rank=d+(d>a.range and 500 or 0)-(current==u and 130 or 0)-(a.convertTarget==u and 2500 or 0)
            if rank<buildingScore then building,buildingScore=u,rank end
        end
    end
    local nearby=E.GetUnitsInRadius(a.ref,limit,FOE,false) or {}
    for _,u in pairs(nearby) do consider(u) end
    for _,u in ipairs(a.towers) do consider(u) end
    if validRef(session.ancient) then consider(session.ancient) end
    if NPCs.InRadius and (depth<3800 or not best and (not building or m.readNumber(m.priority,1,3,1)~=2)) then
        if not a.localScan or now>=a.localScan or not a.localOrigin or a.pos:Distance2D(a.localOrigin)>175 then
            a.localScan,a.localOrigin=now+(session.fastWave and 0.055 or 0.12),Vector(a.pos.x,a.pos.y,a.pos.z)
            a.localUnits=NPCs.InRadius(a.pos,limit,hero.team,Enum.TeamType.TEAM_BOTH or FOE) or {}
        end
        for _,u in pairs(a.localUnits) do consider(u) end
    end
    if ancient and (not building or a.pos:Distance2D(pos(ancient))<=a.range) then
        building=ancient
        if m.readNumber(m.priority,1,3,1)~=3 then best=nil end
    end
    if not best and (not building or m.readNumber(m.priority,1,3,1)==3) then
        if not scanned then Combat.routeScan(a,tp,mode) scanned=true end
        for _,u in ipairs(a.localWaves) do consider(u) end
    end
    if best and a.pos:Distance2D(pos(best))>a.range and (fortified or ancient) then best=nil end
    if building and best then
        local priority=m.readNumber(m.priority,1,3,1)
        local gap=a.pos:Distance2D(pos(building))
        local finish=m.finishTower() and gap<=a.range and Engine.push.forecast(building,Engine.push.attackTime(a,building,gap)-0.05)<=damage(a,building)
        if priority==2 or priority==1 and (not bestKill or finish) and (gap<=a.range or a.convertTarget==building) then best=nil end
    end
    if not building and not ancient and not bestKill and tp and mode==1 and m.relief()
        and Engine.push.relief(a,tp) then return true end
    a.siegeWave=building and not best and pack or nil
    if best or building then
        a.waveFocus,a.waveEdge=best,best and anchor or nil
        if not best and ancient and building==ancient then
            a.camp,a.route,a.objective=nil,nil,nil
            local p=pos(ancient)
            local gap=a.pos:Distance2D(p)
            if gap<a.range*0.52 or depth+100<p:Distance2D(well) then
                local point=toward(p,Combat.homeWell(),a.range-65)
                if clear(a.pos,point) and Combat.pushPath(a.pos,point) then return move(a,point,"Позиция") end
            elseif gap>a.range then
                local point=toward(p,a.pos,math.max(0,a.range-55))
                if not Combat.pushPath(a.pos,point) then point=toward(p,Combat.homeWell(),a.range-55) end
                return move(a,point,"К трону")
            end
        end
        if Engine.push.clearPack(a,pack,best or building,not best,false,best~=nil and bestKill) then
            a.camp=nil
            return true
        end
        if best and a.pos:Distance2D(pos(best))>a.range then
            a.waveSkip={p=Combat.snapshot(pos(best)),untilTime=now+1.25}
            a.route,a.objective=nil,nil
        end
    end
    a.waveFocus,a.waveEdge=nil,nil
    if fortified or ancient then return Combat.baseHold(a,fortified and "Защита" or "Осада") end
    if session.thronePoint and a.pos:Distance2D(session.thronePoint)<=a.range+120 then
        return Combat.baseHold(a,"У трона")
    end
    if not scanned then Combat.routeScan(a,tp,mode) end
    if not planned then Engine.push.planRoute(a,tp,mode) end
    local goal=a.route or forward(a)
    local arrival=m.waveBudget() and Engine.push.waveETA(a)
    local localWave=arrival and arrival<=2.8 and (a.ttl<=0 or arrival+0.5<a.ttl)
    if mode==1 and not localWave and Engine.push.autoTravel(a,tp) then return true end
    if not Combat.pushPath(a.pos,goal) then
        local retreat=depth-1650
        if retreat<=0 then return Combat.baseHold(a,"У базы") end
        goal=toward(a.pos,goal,math.min(retreat,a.pos:Distance2D(goal)))
        if not Combat.pushPath(a.pos,goal) then return Combat.baseHold(a,"У базы") end
    end
    local waveSoon=false
    if session.fastWave and a.objective and seen(a.objective) then
        local p=pos(a.objective)
        local d=a.pos:Distance2D(p)
        waveSoon=d<=a.reach and math.max(0,d-a.range)/speed(a.ref)<=2.0
            and not Combat.waveBlocked(a,p) and not Combat.defended(a,a.objective,p)
            and creepHealth(a,a.objective,d)>0
    end
    if waveSoon or localWave then a.camp=nil
    elseif (not a.pin or project(a.pos,a.pin,a.pin).gap<1400) and Engine.push.forest(a,goal,nearby) then return true end
    if Combat.jump(a,goal) then return true end
    if move(a,goal,"Пуш","wave") then return true end
    a.action="Нет пути"
    if not a.pathFailure then a.refresh,a.route=nil,nil end
    return false
end

local function setFocus(u)
    if not u then focus.ref=nil
    elseif focus.ref~=u then focus:init(u)
    else focus._last_update_time=0 focus:update() end
end
function Combat.opener(a,u,allowSilence)
    local list=Combat.list(a)
    if #list==0 then return math.huge end
    local d=a.pos:Distance2D(pos(u))
    if a.volley or a.teleport or N.IsChannellingAbility(a.ref)
        or a.pending and not a.pending.applied and now<a.pending.untilTime and validRef(a.pending.ref) and (A.GetCooldown(a.pending.ref) or 0)<=0 then return math.huge end
    local fallback
    for _,id in ipairs(list) do
        local hard=id=="item_sheepstick" or id=="item_abyssal_blade"
        if hard or allowSilence and (id==THORN or id=="item_orchid") then
            local ab=ready(a,id)
            if ab and d<=Combat.itemReach(a,ab) and not Combat.waitInvis(a)
                and Combat.controlAllowed(a,u,id,ab) then
                local t=Combat.impactTime(a,u,id,ab)
                if hard then return t end
                fallback=t+0.07
            end
        end
    end
    return fallback or math.huge
end
function Combat.controlTime(a,u,item)
    if not alive(a.ref) or not seen(u) or Combat.helping(a) then return math.huge end
    if a.teleport or a.volley or N.IsChannellingAbility(a.ref) or a.pending and now<a.pending.untilTime
        and not a.pending.applied and validRef(a.pending.ref) and (A.GetCooldown(a.pending.ref) or 0)<=0 then return math.huge end
    if Combat.selectedItem(a,item) then
        local ab=ready(a,item)
        if ab and a.pos:Distance2D(pos(u))<=Combat.itemReach(a,ab) and not Combat.waitInvis(a)
            and Combat.controlAllowed(a,u,item,ab) then
            return Combat.impactTime(a,u,item,ab)
        end
    end
    return math.huge
end
function Combat.doubleFirst(u)
    if not u or clone.target~=u or clone.mode~="battle" or clone.longChase or Combat.helping(clone) then return false end
    if m.link() and N.IsLinkensProtected and N.IsLinkensProtected(u) then
        if (session.links[u] or -math.huge)>now then return false end
        local h,c=Combat.linkPlan(main,u),Combat.linkPlan(clone,u)
        return c~=nil and (h==nil or c.score+0.025<h.score)
    end
    if m.adaptive() and m.tpHex() and m.quick() and has(u,"modifier_teleporting") and not protected(u) then
        local first=Combat.controlTime(main,u,"item_sheepstick")
        local second=Combat.controlTime(clone,u,"item_sheepstick")
        if first~=second then return second<first end
    end
    if m.sequence() and not protected(u) and not reflect(u) then
        if (session.hard[u] or -math.huge)<=now then
            local h,c=Combat.opener(main,u,false),Combat.opener(clone,u,false)
            if h<math.huge or c<math.huge then return c+0.008<h end
        end
        if not Combat.currentMark(u) and not has(u,SILENCE) then
            local h,c=Combat.controlTime(main,u,THORN),Combat.controlTime(clone,u,THORN)
            h=math.min(h,Combat.controlTime(main,u,"item_orchid"))
            c=math.min(c,Combat.controlTime(clone,u,"item_orchid"))
            if h<math.huge or c<math.huge then return c+0.008<h end
        end
        if (session.holds[u] or -math.huge)<=now then
            local h=math.min(Combat.controlTime(main,u,"item_rod_of_atos"),Combat.controlTime(main,u,"item_gungir"))
            local c=math.min(Combat.controlTime(clone,u,"item_rod_of_atos"),Combat.controlTime(clone,u,"item_gungir"))
            if h<math.huge or c<math.huge then return c+0.008<h end
        end
        if #session.fields==0 then
            local function fieldETA(a)
                if a.target~=u or a.mode~="battle" or a.pending or a.teleport or Combat.helping(a)
                    or not alive(a.ref) or not a.profile.spells(W) or Combat.waitInvis(a)
                    or N.IsChannellingAbility(a.ref) or a.pos:Distance2D(pos(u))>a.range+100 then return math.huge end
                local s=spell(a,W)
                return s and Combat.point(s) or math.huge
            end
            local h,c=fieldETA(main),fieldETA(clone)
            if h<math.huge or c<math.huge then return c+0.008<h end
        end
        local h,c=Engine.duo.fluxETA(main,u),Engine.duo.fluxETA(clone,u)
        if h<math.huge or c<math.huge then return c+0.008<h end
    end
    local defense=Combat.defense(u)
    if defense and not defense.barrier and (defense.purge or defense.immune or defense.reflect)
        and (m.quick() or m.burst()) and not protected(u) and (session.hard[u] or -math.huge)<=now then
        local h1=Combat.controlTime(main,u,"item_sheepstick")
        local h2=Combat.controlTime(clone,u,"item_sheepstick")
        if h2<math.huge and h1==math.huge and Combat.controlTime(main,u,"item_abyssal_blade")==math.huge then return true end
        if m.probe() and defense.purge and not defense.immune and not defense.reflect and h1==math.huge and h2==math.huge
            and not N.IsChannellingAbility(u) and not session.marks[u] and (not defense.retryAt or now>=defense.retryAt)
            and clone.profile.spells(Q) and Combat.controlTime(main,u,THORN)<math.huge then
            local q=spell(clone,Q)
            if q and clone.pos:Distance2D(pos(u))<=Combat.range(q) and not Combat.waitInvis(clone) then return true end
        end
    end
    if m.burst() and not has(u,SILENCE) and not protected(u) and not reflect(u)
        and (session.hard[u] or -math.huge)<=now and not has(u,"modifier_sheepstick_debuff") and not has(u,"modifier_lion_voodoo") then
        local hex="item_sheepstick"
        local h1,h2=Combat.controlTime(main,u,hex),Combat.controlTime(clone,u,hex)
        if h2<math.huge and h1==math.huge then return true end
        if h1<math.huge and h2<math.huge then
            local b1,b2=Combat.controlTime(main,u,THORN),Combat.controlTime(clone,u,THORN)
            if b1<math.huge or b2<math.huge then return math.max(h2,b1)<math.max(h1,b2) end
            return h2+0.015<h1
        end
    end
    if not m.burst() and m.chain() and (has(u,"modifier_sheepstick_debuff") or has(u,"modifier_lion_voodoo")) and not has(u,SILENCE) then
        local first,second=Combat.controlTime(main,u,THORN),Combat.controlTime(clone,u,THORN)
        if first~=second then return second<first end
    end
    if not m.quick() or (session.hard[u] or -math.huge)>now then return false end
    local interrupt=N.IsChannellingAbility(u)
    local second=Combat.opener(clone,u,interrupt)
    if second==math.huge or reflect(u) or protected(u) then return false end
    local first=Combat.opener(main,u,interrupt)
    if first==math.huge and not interrupt and m.readNumber(m.selection,1,6,1)~=4 and not session.lock then return false end
    return second+0.035<first
end
function Combat.score(a,u,d,partner)
    local hp=Combat.health(u)
    local point=pos(u)
    local hit=d<=a.range and Combat.canAttack(a.ref,u)
    local physical=math.max(0,Combat.physical(a.ref,u))
    local finishing=hit and physical>0 and hp<=physical
    local paired=partner and alive(partner.ref) and partner.pos and not Combat.helping(partner)
        and not partner.teleport and partner.pos:Distance2D(point)<=partner.range and Combat.canAttack(partner.ref,u)
    local perHit=physical+(paired and math.max(0,Combat.physical(partner.ref,u)) or 0)
    local walk=math.max(0,d-a.range)/math.max(100,speed(a.ref))
    if m.smartETA() and d>a.range+90 and N.IsRunning(u) then walk=Combat.chaseETA(a,u,d,a.range) end
    walk=math.max(0,math.min(12,walk))
    local cycle=math.max(0.2,N.GetSecondsPerAttack and N.GetSecondsPerAttack(a.ref,false) or 1)
    local first=math.max(walk,math.max(0,(a.nextAttack or now)-now))
    local hits=math.min(18,math.ceil(hp/math.max(1,perHit)))
    local eta=first+math.max(0,hits-1)*cycle
    local cost=walk*280+math.min(12,eta)*135+d*0.06
    if hit then cost=cost-95 end
    if paired then cost=cost-160 end
    if a.target==u and Engine.duo.windingUp(a,u,d) then cost=cost-95 end
    if a.ttl and a.ttl>0 and walk>a.ttl then cost=cost+900 end
    if a.target==u and ((session.hard[u] or -math.huge)>now or has(u,SILENCE)) then cost=cost-100 end
    local barrier=Combat.barrier(u)
    if barrier=="phase" or barrier=="aeon" then cost=cost+1800
    elseif not Combat.attackable(a.ref,u) then cost=cost+800 end
    if protected(u) and not finishing then cost=cost+160 end
    local preference=m.readNumber(m.priorityMode,1,4,1)
    if preference==2 then cost=cost+hits*95
    elseif preference==3 and hit and paired then cost=cost-350
    elseif preference==4 and session.cursorAvailable and Input.GetWorldCursorPos then
        local cursor=Input.GetWorldCursorPos()
        if cursor then cost=cost+math.min(1400,cursor:Distance2D(point))*0.85 end
    end
    if finishing then cost=cost-800 end
    if #session.shots>0 and Combat.shotComing(u) then cost=cost+1800 end
    local interrupt=(N.IsChannellingAbility(u) or m.tpHex() and has(u,"modifier_teleporting")) and m.quick() and not protected(u)
        and (Combat.opener(a,u,true)<math.huge or paired and Combat.opener(partner,u,true)<math.huge)
    if interrupt then cost=cost-2400 end
    return cost
end
function Combat.distant(a)
    if a.farAt==session.frameTick then return a.far end
    local mode=m.readNumber(m.selection,1,6,1)
    local limit=m.readNumber(m.comboRange,2100,24000,8000)
    if session.cursorAvailable and (mode==3 or mode==5 or mode==6) then
        local cursor=Input.GetWorldCursorPos()
        if cursor then
            local edge=a.pos:Distance2D(cursor)+m.readNumber(m.cursorRadius,100,1200,350)
            limit=mode==3 and edge or math.max(limit,edge)
        end
    end
    local list,found={},{}
    local function add(u)
        if u and not found[u] and hostile(u) and a.pos:Distance2D(pos(u))<=limit then
            list[#list+1]=u
            found[u]=true
        end
    end
    for _,u in ipairs(a.enemies) do add(u) end
    if limit>1650 then
        for _,u in ipairs(near(a.ref,limit)) do add(u) end
    end
    if session.cursorAvailable and Input.GetNearestHeroToCursor then add(Input.GetNearestHeroToCursor(hero.team,FOE)) end
    a.farAt,a.far=session.frameTick,list
    return list
end
local function choose(a,partner)
    local mode=m.readNumber(m.selection,1,6,1)
    if mode==3 and not session.cursorAvailable then
        local u=a.target
        if u and safeTarget(u) and (N.IsKillable(u) or Engine.duo.window(u)) and not reflect(u) then return u end
        return nil
    end
    local cursor=mode==3 and Input.GetWorldCursorPos() or nil
    if mode==3 and not cursor then return nil end
    if mode==1 or mode==4 then
        local owner=a
        local v=volley(owner)
        if not v and partner and a.target and a.target==partner.target then
            owner=partner
            v=volley(owner)
        end
        if v and owner.volley.confirmed and Combat.availableEnemy(v) and not has(v,"modifier_item_aeon_disk_buff")
            and (owner==a or a.pos:Distance2D(pos(v))<=m.readNumber(m.comboRange,2100,24000,8000)) then return v end
    end
    local radius=cursor and m.readNumber(m.cursorRadius,100,1200,350) or nil
    local best,min,nearDist,blocked=nil,math.huge,math.huge,nil
    local oldScore
    local function consider(u)
        if not safeTarget(u) then return end
        local holding=a.target==u and Engine.duo.window(u)
        if not N.IsKillable(u) and not holding then return end
        local p=pos(u)
        local d=a.pos:Distance2D(p)
        local score=d
        if mode==1 and a.target==u and d<=a.range and a.orders.kind=="attack" then
            score=score-35
        end
        if mode==2 then score=Combat.readHealth(u) or math.huge
        elseif mode==4 then
            if (has(u,"modifier_invulnerable") or has(u,"modifier_item_manta_phase") or has(u,"modifier_manta_phase")) and not holding then return end
            score=Combat.score(a,u,d,partner)
            if holding then score=score+600 end
            if a.target==u then oldScore=score end
        elseif cursor then
            score=cursor:Distance2D(p)
            if score>radius then return end
        end
        if reflect(u) then blocked=blocked or u return end
        local earlier=false
        if score==min and d==nearDist and best and E.GetIndex then
            local i,j=E.GetIndex(u),E.GetIndex(best)
            earlier=type(i)=="number" and type(j)=="number" and i<j
        end
        if score<min or score==min and (d<nearDist or earlier) then
            best,min,nearDist=u,score,d
        end
    end
    local retained=a.target and mode==4 and m.sustained() and seen(a.target)
        and a.pos:Distance2D(pos(a.target)) or 0
    if mode==2 or cursor and a.pos:Distance2D(cursor)+radius>1650 then
        for _,v in ipairs(Combat.distant(a)) do consider(v) end
    else
        for _,v in ipairs(a.enemies) do consider(v) end
        if best and retained>1650 and retained<=math.min(m.readNumber(m.comboRange,2100,24000,8000),1920) then consider(a.target) end
        if not best then
            for _,v in ipairs(Combat.distant(a)) do
                if #a.enemies==0 or a.pos:Distance2D(pos(v))>1650 then consider(v) end
            end
        end
    end
    local v=volley(a)
    if v and a.pos:Distance2D(pos(v))>1650 and a.volley.confirmed then consider(v) end
    if mode==4 and best then return Engine.duo.holdFocus(a,best,min,oldScore) end
    return best or blocked
end
local function escortTarget()
    if not m.guard() or Combat.helping(clone) then return nil end
    local radius=m.readNumber(m.guardRadius,300,1600,900)
    local best,min,blocked=nil,math.huge,nil
    for _,u in ipairs(main.enemies) do
        if safeTarget(u) and N.IsKillable(u) then
            local p=pos(u)
            local distance=main.pos:Distance2D(p)
            if distance<=radius and clone.pos:Distance2D(p)<=Engine.duo.reach(clone) then
                local score=distance-(clone.mode=="escort" and clone.target==u and 75 or 0)
                if main.attacker==u and now<main.attackerUntil then score=score-radius end
                if N.IsChannellingAbility(u) and not protected(u) then score=score-radius*0.8 end
                if clone.pos:Distance2D(p)<=clone.range and Combat.health(u)<=damage(clone,u) then score=score-160 end
                if reflect(u) then blocked=blocked or u
                elseif score<min then best,min=u,score end
            end
        end
    end
    return best or blocked
end
local function trace(a,held,u)
    if not held then a.trace=nil return end
    if not u and not a.trace then return end
    local mode=m.readNumber(m.selection,1,6,1)
    if u then
        local p=pos(u)
        local t=a.trace or {}
        if t.ref~=u or not t.p or t.p.x~=p.x or t.p.y~=p.y or t.p.z~=p.z then t.p=Vector(p.x,p.y,p.z) end
        t.ref,t.at,t.mode,t.done=u,now,mode,nil
        local motion=a.motion
        t.blocked=m.adaptive() and m.fogSpark() and (reflect(u) or Combat.barrier(u)~=nil)
        t.lead=nil
        if motion and motion.u==u and motion.vx and now-motion.at<0.14 and not (motion.turnUntil and now<motion.turnUntil) then
            local q=ground(Vector(p.x+motion.vx*0.42,p.y+motion.vy*0.42,p.z))
            if clear(p,q) and Combat.pushPath(p,q) then t.lead=q end
        end
        a.trace=t
        return
    end
    local t=a.trace
    if not t or t.done then return end
    if mode==3 and not session.cursorAvailable then return end
    local cursor=mode==3 and Input.GetWorldCursorPos() or nil
    if t.mode~=mode or mode==3 and (not cursor or cursor:Distance2D(t.p)>m.readNumber(m.cursorRadius,100,1200,350)) then
        a.trace=nil
        return
    end
    local grace=(mode==5 or mode==6) and m.readNumber(m.lockFog,0,5,3) or 3
    if now-t.at>grace or not alive(t.ref) or seen(t.ref) then t.done=true return end
    if t.lead and a.pos:Distance2D(t.p)<230 then return t.lead end
    return t.p
end
function Engine.commit(a,mode,target,dropTarget)
    Combat.observe(a,target)
    if a.target~=target then
        if a.volley and a.volley.target~=target then a.volley=nil end
        a.hexTarget,a.hexSeen,a.pathFailure,a.altCast=nil,nil,nil,nil
        a.focusStart=target and now or nil
        a.offenseAt=nil
        a.follow,a.strategyName=nil,nil
        a.landedFor,a.aimAt,a.fieldSeek,a.fieldRetry,a.pikeTurnRetry,a.pikeFollow=nil,nil,nil,nil,nil,nil
        if target then a.camp,a.nextCamp,a.refresh=nil,nil,nil end
        a.disengage,a.walk,a.flank,a.stepShot,a.progress=nil,nil,nil,nil,nil
        for _,z in ipairs(session.fields) do
            if z.second and (z.caster==a.ref or z.partner==a.ref) then z.second=nil end
        end
    end
    if a.mode~=mode then
        if mode~="manual" then a.stopWhenIdle=nil end
        a.siegeWave,a.escortProbe,a.atHero=nil,nil,nil
        a.arrived,a.nextCamp=nil,nil
        a.walk,a.turn,a.progress=nil,nil,nil
        a.camp,a.refresh,a.route,a.disengage=nil,nil,nil,nil
        a.objective,a.waveSample,a.localScan,a.localUnits=nil,nil,nil,nil
        a.waveFocus,a.waveEdge,a.waveSkip,a.waveDanger=nil,nil,nil,nil
        if mode=="manual" then
            if (a==main or not session.manual) and a.orders.kind and a.orders.kind~="stop"
                and (a==clone or dropTarget or a.orders.kind=="move" and (a.mode=="battle" or a.mode=="search") or a.orders.target and not safeTarget(a.orders.target)) then
                a.stopWhenIdle=true
            end
            a.orders,a.volley={},nil
        end
    end
    a.mode,a.target=mode,target
end
function Combat.releaseHelp(a)
    if not alive(a.ref) or not a.helpOrder then return end
    if a.orders==a.helpOrder and a.orders.kind=="move" and not N.IsChannellingAbility(a.ref) then
        a.stopWhenIdle=true
        a.orders={}
    end
    a.helpOrder,a.walk,a.route,a.refresh=nil,nil,nil,nil
end
function Combat.updateHelp(live,held,toggle)
    local state=session.escape
    if held and not state then
        state={start=now,used={},owner=live and clone.ref}
        session.escape=state
        local push=session.force
        if push then
            state.used[push.caster]=true
            if push.fromClone then state.sent=push.at end
        end
        if live then session.manual,session.block=nil,nil end
    end
    if not state then return end
    local readyInRange=false
    if live and held and not state.free and not state.done and not state.used[main.ref] and not session.force then
        local item=Combat.escapeTool(clone)
        local owned=item or clone.profile.pike()~=1 and (findItem(clone,PIKE) or findItem(clone,"item_force_staff"))
        local gap=clone.pos:Distance2D(main.pos)
        local range=owned and Combat.allyReach(clone,owned) or 0
        readyInRange=item and gap<=range and not N.IsChannellingAbility(clone.ref)
        state.cloneFirst=state.blinked and clone.pending and clone.pending.landing~=nil or owned and (A.GetCooldown(owned) or 0)<=0 and gap<=range+300 or false
    end
    if not state.free and (not held or not live or state.owner~=clone.ref or session.manual or toggle
        or state.done or state.noTool or not session.force and not readyInRange and now-state.start>=1.35) then
        state.free=true
        if live and state.owner==clone.ref then
            Combat.releaseHelp(clone)
            if not toggle and not session.manual and not session.paused and not session.auto and m.resumePush() then
                session.auto=true
            end
        end
    end
    if not held then
        Combat.releaseHelp(main)
        session.escape=nil
    end
end
function Combat.escapeTool(a)
    if m.readNumber(a.profile.pike,1,3,3)==1 then return end
    return ready(a,PIKE) or ready(a,"item_force_staff")
end
function Combat.allyReach(a,ab)
    local reach=special(ab,"cast_range_ally")
    if reach<400 or reach>1800 then reach=550 end
    local bonus=N.GetCastRangeBonus and N.GetCastRangeBonus(a.ref)
    return reach+(type(bonus)=="number" and bonus>=0 and bonus<10000 and bonus or 0)
end
function Combat.escape(a)
    a.stage="Combat.escape"
    local home=Combat.homeWell()
    local dist=main.pos:Distance2D(home)
    if dist<180 then session.escape.noTool=true return stop(a,"На базе") end
    local state=session.escape
    if dist<=650 then state.noTool=true end
    local moving=Combat.pushActive()
    local gap=a.pos:Distance2D(main.pos)
    local tool=Combat.escapeTool(a)
    local rot=E.GetRotation and E.GetRotation(main.ref)
    local dir=rot and rot:GetForward()
    local wait=a==main and not state.free and not state.done and state.cloneFirst
    if a==clone and tool and not Combat.waitInvis(a) and not moving and not session.force and not state.done and not state.used[main.ref]
        and not state.sent and not state.blinked and dist>650 and gap>Combat.allyReach(a,tool)
        and Combat.blinkAid(a,Combat.allyReach(a,tool)) then
        state.cloneFirst,state.blinked=true,true
        return true
    end
    if tool and not wait and not moving and not session.force and not state.used[a.ref] and dist>650
        and (a==main or not state.done and not state.used[main.ref] and gap<=Combat.allyReach(a,tool))
        and dir and not N.IsChannellingAbility(main.ref) and Combat.interactable(main.ref) then
        local length=Combat.pikeLength(tool,false)
        local q=ground(main.pos+dir*length)
        local gain=q and dist-q:Distance2D(home) or -math.huge
        local away=q and (not main.threat or q:Distance2D(pos(main.threat))>main.dist+160)
        if q and gain>length*0.58 and (away or gain>length*0.8) and landing(main,q)
            and (not GridNav or not GridNav.IsTraversable or GridNav.IsTraversable(q))
            and Combat.pushHero(a,tool,state) then return true end
    end
    if a==main then
        if moving or session.force then a.action="Спасение" return true end
        local hint=wait and dir and ground(main.pos+dir*(tool and Combat.pikeLength(tool,false) or 600))
        if wait and dist>650 and hint and hint:Distance2D(home)<dist-360 and now-state.start<1.35 then
            return stop(a,"Жду Pike")
        end
        return move(a,home,"К базе")
    end
    if tool and not state.sent and not state.used[main.ref] and dist>650 and state.cloneFirst then
        if gap>Combat.allyReach(a,tool)-70 then return move(a,toward(main.pos,home,160),"К герою") end
        a.action="Жду разворот"
        return true
    end
    for _,id in ipairs(m.support()) do
        if not state.used[id] and not (supportBuff[id] and has(main.ref,supportBuff[id])) then
            local ab=ready(a,id)
            if ab and gap<=Combat.itemReach(a,ab) and Combat.interactable(main.ref) and use(a,ab,main.ref,"Помощь") then
                state.used[id]=true
                return true
            end
        end
    end
    if not tool and not state.sent and gap>400 then
        for _,id in ipairs(m.support()) do
            if not state.used[id] and ready(a,id) then return move(a,toward(main.pos,home,160),"К герою") end
        end
    end
    if state.sent or state.used[main.ref] or not tool then
        if not state.sent and (not state.cloneFirst or state.used[main.ref]) then state.noTool=true end
        a.action="Готов"
        return true
    end
    return move(a,toward(main.pos,home,180),"К герою")
end
function Engine.duo.dagonEnabled(a)
    for _,id in ipairs(a.itemPlan or {}) do
        if id:match("^item_dagon") then return true end
    end
    return false
end
Engine.duo.exits={
    {"modifier_eul_cyclone","Eul"},
    {"modifier_wind_waker","Wind Waker"},
    {"modifier_obsidian_destroyer_astral_imprisonment_prison","Astral"},
    {"modifier_shadow_demon_disruption","Disruption"}
}
function Engine.duo.window(u)
    if not u or not m.adaptive() or not m.returnSpark() or not seen(u) then return end
    if session.windowUnit==u and session.windowAt==session.frameTick then return session.window end
    session.windowUnit,session.windowAt,session.window=u,session.frameTick,nil
    for _,pair in ipairs(Engine.duo.exits) do
        if has(u,pair[1]) then
            local left=Combat.remaining(u,pair[1])
            if left>0 and left<=12 then
                session.window={id=pair[1],name=pair[2],left=left}
                return session.window
            end
        end
    end
end
function Engine.duo.exitPoint(a,u,s,p,latest)
    if not m.exitSpread() or not latest or latest.u~=u or latest.owner==a.ref or now>=latest.expires then return p end
    local offset=math.min(240,Combat.sparkRadius(s.ref)*0.58)
    local source=alive(main.ref) and main.pos or a.pos
    if p:Distance2D(source)<50 then source=a.pos end
    local dx,dy=p.x-source.x,p.y-source.y
    local length=math.max(1,p:Distance2D(source))
    local function point(x,y)
        local q=ground(Vector(p.x+x*offset/length,p.y+y*offset/length,p.z))
        if a.pos:Distance2D(q)<=Combat.range(s)-8 and clear(p,q) and Combat.pushPath(p,q)
            and (not GridNav or not GridNav.IsTraversable or GridNav.IsTraversable(q)) then return q end
    end
    return point(dx,dy) or point(-dy,dx) or point(dy,-dx) or p
end
function Engine.duo.prepareExit(a,u,w)
    local p=pos(u)
    local gap=a.pos:Distance2D(p)
    local s=a.profile.spells(F) and spell(a,F)
    if s and not Combat.waitInvis(a) and not volley(a) and gap<=Combat.range(s)-4 then
        local latest=session.exitSpark
        local cast=Combat.point(s)
        local arm=armTime(s.ref)
        if (not latest or latest.u~=u or latest.owner~=a.ref or now>=latest.expires)
            and w.left<=arm+cast+delayOut()+0.455 and Combat.pushPath(a.pos,p) then
            local destination=Engine.duo.exitPoint(a,u,s,p,latest)
            if destination and w.left<=arm+Combat.castLead(a,s.ref,cast,destination)+0.035
                and castAt(a,s,destination,"К выходу") then
                session.exitSpark={owner=a.ref,u=u,expires=now+w.left}
                a.pending.exitTrap=session.exitSpark
                return true
            end
        end
    end
    if gap>a.range+65 and Combat.pushPath(a.pos,p) then
        local nextPoint=toward(p,a.pos,math.max(190,a.range-85))
        if clear(a.pos,nextPoint) then return move(a,nextPoint,"К выходу") end
    end
    return stop(a,"Жду "..w.name)
end
function Engine.duo.holdFocus(a,nextUnit,score,oldScore)
    local old=a.target
    local duration=m.readNumber(m.focusTime,0,1500,620)*0.001
    if duration<=0 or not old or not nextUnit or nextUnit==old or not oldScore or not m.sustained()
        or not a.focusStart or now-a.focusStart>duration or not Combat.availableEnemy(old) or reflect(old)
        or has(old,"modifier_item_aeon_disk_buff") or N.IsChannellingAbility(nextUnit) then return nextUnit end
    local nextGap=a.pos:Distance2D(pos(nextUnit))
    if nextGap<=a.range and Combat.health(nextUnit)<=damage(a,nextUnit) and Combat.canAttack(a.ref,nextUnit) then return nextUnit end
    if a.pos:Distance2D(pos(old))>a.range+335 and nextGap<=a.range then return nextUnit end
    local margin=(session.rage and 420 or 520)*(1-(now-a.focusStart)/duration)
    if #session.shots>0 and Combat.shotComing(old) then return nextUnit end
    if oldScore<=score+margin then return old end
    return nextUnit
end
function Engine.duo.afterRevive(frame)
    local u=session.finishEnemy
    if not u then return end
    if not frame.live or not frame.heroAlive or not m.keepBattle() or frame.comboHeld or frame.toggle
        or session.saving or session.manual or session.paused or session.block or session.lock
        or now>=session.finishDeadline or not Combat.availableEnemy(u) or reflect(u)
        or has(u,"modifier_item_aeon_disk_buff") or clone.pos:Distance2D(pos(u))>math.min(clone.range+290,clone.reach)
        or not Combat.pushPath(clone.pos,pos(u)) then
        session.finishEnemy=nil
        return
    end
    return u
end

function Engine.duo.trap(a,u,p,r)
    local last=session.trap
    if not last or last.u~=u or last.source==a.ref or last.untilTime<=now or not a.partner
        or not m.adaptive() or not m.spread() or not N.IsRunning(u) or Combat.heldTime(u)>0.25
        or N.IsChannellingAbility(u) or m.readNumber(m.sparkLead,0,100,65)==0 then return p end
    if p:Distance2D(last.p)>r*0.85 then return p end
    if a.motion and a.motion.u==u and a.motion.turnUntil and a.motion.turnUntil>now then return p end
    local actual=pos(u)
    local d=p:Distance2D(actual)
    if d<30 then return p end
    local behind=toward(p,actual,math.min(r*1.04,d))
    if behind:Distance2D(last.p)>=r*0.65 and clear(p,behind) then return behind end
    local ahead=toward(actual,p,d+r*0.87)
    if ahead:Distance2D(last.p)>=r*0.65 and clear(p,ahead) and Combat.pushPath(actual,ahead) then return ahead end
    return p
end
function Engine.duo.finish(a,u)
    if (a.nextAttack or a.recovery or -math.huge)>now or a.teleport or Combat.helping(a)
        or a.pending and now<a.pending.untilTime or N.IsChannellingAbility(a.ref)
        or Combat.waitInvis(a) or not Combat.canAttack(a.ref,u) then return 0 end
    local d=a.pos:Distance2D(pos(u))
    if d>a.range-((N.IsRunning(u) and 25) or 0) then return 0 end
    local flight=N.GetAttackProjectileSpeed and N.GetAttackProjectileSpeed(a.ref) or 0
    local point=N.GetAttackAnimationTime and N.GetAttackAnimationTime(a.ref) or 0.3
    if point+d/(flight>0 and flight or 900)>1.05 then return 0 end
    return damage(a,u)
end
function Engine.duo.pair(u)
    if not u or not clone.partner or not main.partner or clone.target~=u or not m.adaptive() or Engine.duo.window(u)
        or not m.pairShot() or not safeTarget(u) or protected(u) or reflect(u) or N.IsChannellingAbility(u)
        or has(u,"modifier_item_aeon_disk_buff") or has(u,"modifier_invulnerable")
        or clone.longChase or main.longChase then return end
    local h=Combat.readHealth(u)
    if not h then return end
    local hit=Engine.duo.finish(main,u)
    if hit<=0 or h<=hit then return end
    local hit2=Engine.duo.finish(clone,u)
    if hit2<=0 or h<=hit2 or hit+hit2<h+math.max(6,h*0.035) then return end
    return u
end
function Engine.duo.fog(a)
    if not m.adaptive() or not m.fogSpark() or not a.profile.spells(F) or session.saving or Combat.helping(a)
        or a.cancelSearch or Combat.waitInvis(a) or a.dist<=650 then return false end
    local t=a==clone and a.joined and main.trace or a.trace
    if not t or t.done or not t.lead or t.blocked or seen(t.ref) or not alive(t.ref) then return false end
    local age=now-t.at
    local old=session.fog
    if age<0.07 or age>0.62 or old and old.ref==t.ref and now-old.at<1.35 then return false end
    local s=spell(a,F)
    if not s or (a.unit.mana or 0)-(A.GetManaCost(s.ref) or 0)<Engine.push.budget(a) then return false end
    local delay=armTime(s.ref)+Combat.point(s)+delayOut()
    if a.ttl>0 and a.ttl<delay then return false end
    local length=math.min(440,t.p:Distance2D(t.lead)*(delay+age)/0.42*m.readNumber(m.sparkLead,0,100,65)/100)
    local p=walkableLead(t.p,t.lead,length)
    if not p or not clear(t.p,p) or not Combat.pushPath(t.p,p) or a.pos:Distance2D(p)>Combat.range(s)-8 then return false end
    if session.trap and session.trap.untilTime>now and session.trap.p:Distance2D(p)<295 then return false end
    for _,zone in pairs(session.sparks) do
        if zone.timeout>now+delay and zone.pos:Distance2D(p)<zone.r*0.8 then return false end
    end
    if not castAt(a,s,p,"Разведка Спарком") then return false end
    session.fog={ref=t.ref,at=now}
    a.pending.fog=session.fog
    return true
end
function Engine.duo.tpStop(a,u)
    if not m.tpHex() or not m.adaptive() or not m.quick() or not has(u,"modifier_teleporting")
        or not Combat.availableEnemy(u) or protected(u) or Combat.waitInvis(a) or volley(a)
        or has(u,"modifier_item_aeon_disk_buff") or has(u,"modifier_sheepstick_debuff") then return false end
    local d=a.pos:Distance2D(pos(u))
    local left=Combat.remaining(u,"modifier_teleporting")
    if (session.hard[u] or -math.huge)>now and left>delayOut()+0.04 and m.burst() and a.follow and a.follow.u==u then
        if Combat.thorn(a,u,false) then a.follow=nil return true end
    end
    if (session.hard[u] or -math.huge)>now then
        if d<=a.range then return attack(a,u,"Атака") end
        a.action="Телепорт цели"
        return true
    end
    local id="item_sheepstick"
    local impact=Combat.controlTime(a,u,id)
    if impact==math.huge then return false end
    if left<=impact+0.04 then
        if d<=a.range then return attack(a,u,"Атака") end
        a.action="Телепорт цели"
        return true
    end
    local ab=ready(a,id)
    if not ab or not use(a,ab,u,"Сбить ТП") then return false end
    Combat.followHex(a,u)
    return true
end
function Engine.push.rally(a)
    if not alive(main.ref) then return stop(a,"Нет героя") end
    local gap=a.pos:Distance2D(main.pos)
    if gap<=(a.atHero and 495 or 335) then
        a.atHero=true
        return stop(a,"Рядом",true)
    end
    a.atHero=nil
    if gap>=2600 and m.rallyTP() and m.travel() and not Combat.waitInvis(a)
        and now>=(a.nextRally or -math.huge) and not (a.hurtAt and now-a.hurtAt<1) then
        a.nextRally=now+0.22
        local tp=Engine.push.travelItem(a)
        if tp and (a.unit.mana or 0)>=(A.GetManaCost(tp) or 0)+Engine.push.budget(a) then
            local best,limit=nil,Engine.push.arrive(a,main.pos)-m.readNumber(m.tpGain,1,7,2)
            local towers=Towers.GetAll and Towers.GetAll() or Towers.InRadius(main.pos,2450,hero.team,ALLY)
            for _,u in pairs(towers or {}) do
                if alive(u) and E.GetClassName(u)=="C_DOTA_BaseNPC_Tower" and Engine.push.safeArrival(a,u,false) then
                    local p=pos(u)
                    local d=p:Distance2D(main.pos)
                    local eta=a.tpTime+math.max(0,d-300)/speed(a.ref)
                    if d<2450 and eta<limit and (a.ttl<=0 or eta+1.5<a.ttl) and Combat.pushPath(p,main.pos) then
                        best,limit=p,eta
                    end
                end
            end
            if best and Engine.push.castTravel(a,tp,best,project(best).lane) then
                a.teleport.rally=true
                a.action="ТП к герою"
                return true
            end
        end
    end
    local p=toward(a.pos,main.pos,gap-265)
    if not Combat.waitInvis(a) and Combat.jump(a,p) then return true end
    return move(a,p,"К герою")
end
function Engine.duo.interrupt(a,u)
    if a~=clone or not a.partner or not m.adaptive() or not m.sideControl() or not m.quick()
        or session.lock or m.readNumber(m.selection,1,6,1)==6 or m.readNumber(m.selection,1,6,1)==5 or m.readNumber(m.selection,1,6,1)==3 or a.follow
        or N.IsChannellingAbility(u) or volley(a) or Combat.waitInvis(a) or #a.enemies<2
        or a.pos:Distance2D(pos(u))>a.range+150 or Combat.health(u)<=damage(a,u)*2 then return false end
    if not has(u,"modifier_sheepstick_debuff") and not has(u,SILENCE)
        and Combat.heldTime(u)<0.45 then return false end
    local id="item_sheepstick"
    if not ready(a,id) then return false end
    local best,min=nil,math.huge
    for _,v in ipairs(a.enemies) do
        if v~=u and (N.IsChannellingAbility(v) or m.tpHex() and has(v,"modifier_teleporting"))
            and Combat.availableEnemy(v) and not reflect(v)
            and not protected(v) and not has(v,"modifier_item_aeon_disk_buff")
            and (session.holds[v] or -math.huge)<=now and not has(v,"modifier_sheepstick_debuff") then
            local t=Combat.controlTime(a,v,id)
            if t<min and (not has(v,"modifier_teleporting") or Combat.remaining(v,"modifier_teleporting")>t+0.04) then min,best=t,v end
        end
    end
    if not best then return false end
    local ab=ready(a,id)
    if ab and use(a,ab,best,"Сбить каст") then
        return true
    end
    return false
end
Combat.hardMods={"modifier_sheepstick_debuff","modifier_lion_voodoo","modifier_shadow_shaman_voodoo","modifier_bashed","modifier_stunned","modifier_knockback"}
Combat.hardStates={}
for _,name in ipairs({"STUNNED","HEXED","NIGHTMARED","FEARED","TAUNTED","FROZEN"}) do
    local id=Enum.ModifierState and Enum.ModifierState["MODIFIER_STATE_"..name]
    if id then Combat.hardStates[id]=true end
end
function Combat.hardDuration(u)
    local cached=Combat.controlSnapshot(u)
    if cached and cached.hard~=nil then return cached.hard end
    local left=math.max(Combat.stateDuration(u,Combat.hardStates),Combat.eventControlTime(u,true))
    for _,id in ipairs(Combat.hardMods) do
        if has(u,id) then
            local t=Combat.remaining(u,id)
            if t>left and t<30 then left=t end
        end
    end
    if cached then cached.hard=left end
    return left
end
-- Observed debuffs give an independent timing source when the native snapshot
-- has not caught up yet. A matching destroy event releases the hold immediately.
Combat.controlKinds={}
for _,id in ipairs(controlMods) do Combat.controlKinds[id]=1 end
for _,id in ipairs(Combat.hardMods) do Combat.controlKinds[id]=2 end
function Combat.controlEvent(u,mod,id,created)
    local kind=Combat.controlKinds[id]
    if not kind or not u or not mod then return end
    local rows=session.controlEvents
    local row=rows and rows[u]
    if created then
        local t=Data.curtime
        local ending=Modifier.GetDieTime and Modifier.GetDieTime(mod)
        if type(ending)=="number" and type(t)=="number" then
            local left=ending-Combat.clock(t)
            if left>0 and left<60 then
                if not rows then rows={} session.controlEvents=rows end
                if not row then row={} rows[u]=row end
                row[mod]={ends=t+left,hard=kind==2,hex=id=="modifier_sheepstick_debuff"
                    or id=="modifier_lion_voodoo" or id=="modifier_shadow_shaman_voodoo"}
            end
        end
    elseif row then
        row[mod]=nil
        if not next(row) then rows[u]=nil end
    end
    if session.controlTimes then session.controlTimes[u]=nil end
end
function Combat.noteThreat(src,u)
    if u~=main.ref and u~=clone.ref or not validRef(src) or not validRef(u)
        or N.IsHero and not N.IsHero(src) or not hostile(src) then return end
    local actor=u==main.ref and main or clone
    actor.pressure=actor.pressure or {}
    actor.pressure[src]=Data.curtime+0.65
end
function Engine.duo.crossControl(a,u)
    if a~=clone or not a.partner or a.partner~=main or main.mode~="battle" or not m.adaptive()
        or not m.crossControl() or not m.quick() or session.saving or session.manual or session.block
        or session.lock or m.readNumber(m.selection,1,6,1)==3 or m.readNumber(m.selection,1,6,1)>=5
        or a.follow or a.longChase or volley(a) or Combat.waitInvis(a)
        or #a.enemies<2 or N.IsChannellingAbility(u) or not Combat.canAttack(main.ref,u)
        or a.pos:Distance2D(pos(u))>a.range+120 or Combat.health(u)<=damage(main,u)+damage(a,u) then return false end
    local hex=Combat.selectedItem(a,"item_sheepstick") and ready(a,"item_sheepstick")
    local abyssal=Combat.selectedItem(a,"item_abyssal_blade") and ready(a,"item_abyssal_blade")
    if not hex and not abyssal then return false end
    local held=Combat.hardDuration(u)
    if held<0.92 then return false end
    -- Do not sacrifice the primary Bloodthorn follow-up.
    if m.burst() and a.thornEnabled and not has(u,SILENCE) and Combat.controlTime(a,u,THORN)<math.huge then
        return false
    end
    local pick,chosen,best=nil,nil,-math.huge
    for _,v in ipairs(a.enemies) do
        if v~=u and Combat.availableEnemy(v) and not protected(v) and not reflect(v)
            and not has(v,"modifier_item_aeon_disk_buff") and (session.holds[v] or -math.huge)<=now
            and (session.hard[v] or -math.huge)<=now and Combat.hardDuration(v)<0.12 then
            local target=N.GetAttackTarget and N.GetAttackTarget(v)
            local attack=N.IsAttacking(v) and (target==main.ref or target==a.ref)
            local hit=(main.pressure and (main.pressure[v] or 0)>now) or (a.pressure and (a.pressure[v] or 0)>now)
            local channel=N.IsChannellingAbility(v) or m.tpHex() and has(v,"modifier_teleporting")
            if has(v,"modifier_teleporting") and not m.tpHex() then channel=false end
            if attack or hit or channel then
                local d=a.pos:Distance2D(pos(v))
                for i=1,2 do
                    local id=i==1 and "item_sheepstick" or "item_abyssal_blade"
                    local ab=i==1 and hex or i==2 and abyssal
                    local t=ab and d<=Combat.itemReach(a,ab) and Combat.impactTime(a,v,id,ab) or math.huge
                    if t<math.huge and t+0.48<held and (not has(v,"modifier_teleporting") or not channel
                        or Combat.remaining(v,"modifier_teleporting")>t+0.04) then
                        local score=(channel and 600 or 0)+(hit and 240 or 0)+(target==main.ref and 120 or 0)
                            -d*0.15-t*500+(id=="item_sheepstick" and 30 or 0)
                        if score>best then best,pick,chosen=score,v,id end
                    end
                end
            end
        end
    end
    if not pick then return false end
    local item=ready(a,chosen)
    if not item or not use(a,item,pick,"Перекрёстный контроль") then return false end
    return true
end
function Engine.duo.control(a,u)
    a.stage="Engine.duo.control"
    if Combat.breakLink(a,u) then return true end
    if m.link() and m.linkFallback() and N.IsLinkensProtected and N.IsLinkensProtected(u) then return false end
    if a.follow and (has(u,SILENCE) or not a.thornEnabled) then a.follow=nil end
    if N.IsChannellingAbility(u) and Combat.openCombo(a,u) then return true end
    if Engine.duo.interrupt(a,u) then return true end
    if m.sequence() and not protected(u) and not Combat.waitInvis(a) and not volley(a) then
        local d=a.pos:Distance2D(pos(u))
        if Combat.canOpen(a,d) then
            if Combat.quickTarget(a,u,"item_sheepstick",d) or Combat.quickTarget(a,u,"item_abyssal_blade",d)
                or Combat.runItems(a,u,d,true,true) then return true end
            if Combat.chainEnd(a,u) then return true end
            local held=(session.hard[u] or -math.huge)>now or has(u,"modifier_sheepstick_debuff") or has(u,"modifier_lion_voodoo")
            if (not held or m.burst()) and Combat.thorn(a,u,false) then a.follow=nil return true end
            if not held and (Combat.quickTarget(a,u,"item_orchid",d) or Combat.quickTarget(a,u,"item_rod_of_atos",d)) then return true end
            if Combat.runItems(a,u,d,true) then return true end
        end
        return Engine.duo.crossControl(a,u) or Combat.adapt(a,u)
    end
    return Engine.duo.crossControl(a,u) or Combat.adapt(a,u) or Combat.burst(a,u) or Combat.chainEnd(a,u) or Combat.openCombo(a,u)
end

function Engine.duo.basic(a,u)
    if a~=clone or not u or (a.mode~="battle" and a.mode~="escort") or session.manual or session.block
        or Combat.helping(a) or a.pending or a.teleport or Combat.waitInvis(a) or reflect(u)
        or not Combat.availableEnemy(u) or Engine.duo.window(u) or Combat.barrier(u)=="aeon"
        or N.IsChannellingAbility(a.ref) or not Combat.attackable(a.ref,u)
        or Combat.state(a.ref,"MODIFIER_STATE_HEXED") or Combat.state(a.ref,"MODIFIER_STATE_COMMAND_RESTRICTED")
        or Combat.state(a.ref,"MODIFIER_STATE_NIGHTMARED") or Combat.state(a.ref,"MODIFIER_STATE_FEARED")
        or Combat.state(a.ref,"MODIFIER_STATE_FROZEN") or Combat.state(a.ref,"MODIFIER_STATE_INVULNERABLE")
        or Combat.state(a.ref,"MODIFIER_STATE_TAUNTED") then return false end
    local d=a.pos:Distance2D(pos(u))
    if d<=a.range and Combat.canAttack(a.ref,u) then return attack(a,u,"Атака") end
    if d>a.range and d<=1650 and not Combat.state(a.ref,"MODIFIER_STATE_ROOTED")
        and Combat.pushPath(a.pos,pos(u)) then return Engine.duo.approach(a,u) end
    return false
end
function Engine.decide(a)
    a.stage="Engine.decide"
    local locked=busy(a)
    if locked then
        a.walk=nil
        if a.teleport or has(a.ref,"modifier_teleporting") then a.action=a.teleport and a.teleport.combo and "ТП к цели" or a.teleport and a.teleport.rally and "ТП к герою" or "Телепорт"
        elseif N.IsChannellingAbility(a.ref) then a.action="Применение" end
        return
    end
    a.stage="reaction"
    if session.escape and Combat.helping(a) then
        a.volley=nil
        if rules.can_combo(a.unit) then
            local old=a.orders
            Combat.escape(a)
            if a.orders~=old then a.helpOrder=a.orders end
        else a.action="Контроль" end
        return
    end
    if a==main and session.yieldMain and not Combat.helping(a) then a.action="Вручную" return end
    if a.mode=="manual" and a==clone and session.manual then
        a.action="Вручную"
        return
    end
    if a.mode=="manual" and not danger(a) then
        local needed=a==main and (session.spawnRequested or session.request)
            or a==clone and (Combat.helping(a) or m.emergency() and alive(main.ref) and hp(main.ref)<38 and danger(main))
        if not needed then a.action="Вручную" return end
    end
    local active=a.target and safeTarget(a.target) and not reflect(a.target)
    a.defense=nil
    if active and a.longChase and not Engine.duo.window(a.target) and not Combat.helping(a)
        and not (a==clone and m.emergency() and alive(main.ref) and hp(main.ref)<38 and danger(main)) then
        if Combat.dispel(a,false) then return end
        if not rules.can_combo(a.unit) then a.action="Контроль" return end
        if a==main and not alive(clone.ref) then
            local wanted,target=Combat.spawnTarget(a)
            if wanted and summon(target) then return end
        end
        if Engine.push.join(a,a.target) then return end
        return Engine.duo.approach(a,a.target)
    end
    if active then
        a.validCombo=nil
        focus.distance=a.pos:Distance2D(pos(a.target))
        a.strategyName=Combat.classify(a)
    end
    if Combat.dispel(a,active) then return end
    if active and not (a==clone and Combat.helping(a)) and Combat.immunity(a) then return end
    if active and not Combat.helping(a) and not Combat.waitInvis(a) and (a.mode=="battle" or a.mode=="escort")
        and hp(a.ref)<41 and a.threat and a.dist<330 and Combat.heldTime(a.threat)<0.12
        and not volley(a) and not (a==main and session.yieldMain) then
        if pike(a,a.threat,true) then return end
    end
    a.stage="rules.can_combo"
    if not rules.can_combo(a.unit) then
        if active and Engine.duo.basic(a,a.target) then return end
        a.action,a.walk="Контроль",nil
        return
    end
    a.stage="spawn"
    if a==main and m.spawn() and not alive(clone.ref) and not Combat.helping(a) then
        local wanted,target=Combat.spawnTarget(a)
        -- Explicit requests and safe, already-controlled targets should not wait behind utility casts.
        if wanted and (session.request or session.spawnRequested and not active
            or m.sequence() and active and target and a.mode=="battle"
            or target and (Combat.heldTime(target)>0.12 or a.pos:Distance2D(pos(target))>a.range+180))
            and summon(target) then return end
    end
    if a==clone and alive(main.ref) and Combat.helping(a) and rescue(a,main) then return end
    if a==clone and not session.escape and m.emergency() and alive(main.ref) and hp(main.ref)<38 and danger(main)
        and (session.pushed~=main.threat or now>=(session.pushEnd or 0)) and not volley(a) and rescue(a,main) then return end
    if a.mode=="rally" then return Engine.push.rally(a) end
    if active then Combat.setItems(a,a.target) end
    if active and not Combat.helping(a) and Engine.duo.tpStop(a,a.target) then return end
    if active and not session.rage and a.offenseAt and now<a.offenseAt
        and not Combat.helping(a) and not danger(a) and not N.IsChannellingAbility(a.target)
        and not (a.defense and a.defense.barrier) and not Engine.duo.window(a.target) then
        if Engine.duo.interrupt(a,a.target) then return end
        return Engine.duo.strike(a,a.target)
    end
    if active and not Combat.helping(a) then
        local window=Engine.duo.window(a.target)
        if window then return Engine.duo.prepareExit(a,a.target,window) end
    end
    if active and not Combat.helping(a) and volley(a)==a.target then
        local barrier=Combat.barrier(a.target)
        if barrier=="phase" then a.action="Развеивание" return end
        if barrier~="aeon" and Combat.availableEnemy(a.target) then
            if has(a.ref,"modifier_item_hurricane_pike_range") then
                if not barrier and N.IsChannellingAbility(a.target) and m.quick() and not protected(a.target)
                    and not Combat.waitInvis(a) and Combat.canOpen(a,a.pos:Distance2D(pos(a.target)))
                    and Combat.quickTarget(a,a.target,"item_sheepstick",a.pos:Distance2D(pos(a.target))) then return end
                return attack(a,a.target,"Серия")
            end
            a.action="Пика"
            return
        end
    end
    if a==clone and (Combat.creepGift(a) or Combat.partingShield(a)) then return end
    if a==clone and active and a.mode=="battle" and not a.longChase and Engine.push.join(a,a.target) then return end
    if active and a.follow and a.follow.u==a.target and m.burst() and a.thornEnabled
        and not Combat.helping(a) and not (a.defense and a.defense.barrier)
        and not (N.IsLinkensProtected and N.IsLinkensProtected(a.target))
        and not Combat.waitInvis(a) and not protected(a.target)
        and not Combat.shotComing(a.target) and Combat.canOpen(a,a.pos:Distance2D(pos(a.target)))
        and Combat.thorn(a,a.target,false) then a.follow=nil return end
    if active and m.adaptive() and not Combat.helping(a) and not N.IsChannellingAbility(a.target) and not protected(a.target) then
        if #session.shots>0 and Combat.shotComing(a.target) then
            a.action="Выстрел"
            return
        end
        if #session.shots>0 and Engine.duo.followShot(a,a.target) then return end
        if session.pairShot==a.target and a.partner and Combat.canAttack(a.ref,a.target) then
            a.strategyName="Вместе"
            return attack(a,a.target,"Залп")
        end
        if a.strategyName=="Добить" and (not a.nextAttack or now>=a.nextAttack) and not Combat.waitInvis(a) then
            return attack(a,a.target,"Добивание")
        end
    end
    if active and a.defense and a.defense.barrier=="phase" then a.action="Развеивание" return end
    if active and not Combat.helping(a) and not (a.defense and a.defense.barrier) then
        if Engine.duo.control(a,a.target) then return end
        if Engine.duo.sequence(a,a.target,a.pos:Distance2D(pos(a.target))) then return end
    end
    local canAct=active and not Combat.helping(a) and not Combat.waitInvis(a) and not volley(a)
    local checkedCover=false
    if canAct and a.mode=="battle" and clone.joined and m.readNumber(m.fieldMode,1,3,1)==3 and #session.fields>0
        and not (a.defense and a.defense.barrier) and not (a.partner and a.partner.pending and a.partner.pending.landing) then
        for _,z in ipairs(session.fields) do
            if z.caster~=a.ref and not z.pending and not z.paired and not z.mate and z.ends>now+0.2
                and main.pos and z.pos:Distance2D(main.pos)<z.r then
                checkedCover=true
                if coverOriginal(a) then return end
                break
            end
        end
    end
    if canAct
        and not (a.defense and a.defense.barrier) and not (a.landedFor==a.target and now<a.landUntil) then
        local u=a.target
        local p=pos(u)
        local d=a.pos:Distance2D(p)
        if d>a.range and Engine.duo.fieldStep(a,u) then return end
        if (d>a.range or not m.fieldPosition() and #session.fields>0 and FogOfWar and FogOfWar.IsPointVisible and a.profile.blink())
            and not Engine.duo.windingUp(a,u,d)
            and N.IsKillable(u) and not has(u,"modifier_invulnerable") and not has(u,"modifier_item_aeon_disk_buff")
            and not has(u,"modifier_manta_phase") and not has(u,"modifier_item_manta_phase")
            and (focus:invul_duration(true) or 0)<=0 then
            if Combat.jump(a,p,u) or d>a.range and Engine.duo.chasePike(a,u,d) then return end
            if a==clone and a.autofight and d>a.reach and not session.explicitCombo and not a.pending and not a.aimAt
                and not N.IsChannellingAbility(u) then
                a.ignored,a.ignoreUntil=u,now+0.48
                if a.profile.spells(F) and Engine.duo.spark(a,u) then return end
                Engine.commit(a,"lane")
                a.autofight=nil
                return Engine.push.lane(a)
            end
        end
    end
    if canAct and (a.mode=="battle" or a.mode=="escort") then
        local partner=a==main and clone or main
        local waiting=m.readNumber(m.fieldMode,1,3,1)==3 and clone.joined and alive(partner.ref) and partner.target==a.target
            and partner.pending and partner.pending.landing and now<partner.pending.untilTime
            and partner.pos:Distance2D(partner.pending.origin)<100
        if waiting then a.fieldAttempt=now
        elseif not checkedCover and coverOriginal(a) then return end
        if waiting and hp(a.ref)>=46 and a.landedFor==a.target then a.protectAt=now end
        if not waiting and (Engine.duo.aidField(a) or Engine.duo.earlyField(a)) then return end
        if not waiting and a.landedFor==a.target and now<a.landUntil and a.profile.spells(W)
            and a.pos:Distance2D(pos(a.target))<=a.range and field(a) then
            a.landedFor=nil
            return
        end
    end
    local heldThreat=active and a.target==a.threat and hp(a.ref)>=46
        and ((session.hard[a.target] or -math.huge)>now or has(a.target,"modifier_sheepstick_debuff") or has(a.target,"modifier_lion_voodoo"))
    if not heldThreat and not (a==clone and active and (a.autofight or not alive(main.ref) or a.counter and a.counter.u==a.target) and a.mode=="battle") and a.mode~="lane" and danger(a) and m.readNumber(a.profile.pike,1,3,3)~=1 and not volley(a) then
        if pike(a,a.threat,true) then
            return
        end
        if hp(a.ref)<46 and forceOut(a,a) then return end
    end
    if a.target and reflect(a.target) then
        a.strategyName="Пауза"
        a.volley,a.stepShot=nil,nil
        if a.mode=="escort" and alive(main.ref) then
            local gap=a.pos:Distance2D(main.pos)
            if gap>650 then return move(a,toward(a.pos,main.pos,gap-300),"К герою") end
        end
        return stop(a,"Blade Mail",true)
    end
    if a.mode=="regroup" then return stop(a,"Поиск цели",a.intent~="Нет цели") end
    if a.mode=="search" then
        if Engine.duo.fog(a) then return end
        if a.lastSearch~=a.searchPoint then a.arrived,a.lastSearch=nil,a.searchPoint end
        if a.pos:Distance2D(a.searchPoint)<=65 then a.arrived=true end
        if a.arrived then return stop(a,"Нет обзора") end
        return move(a,a.searchPoint,"Поиск")
    end
    if a==main and not alive(clone.ref) then
        local wanted,target=Combat.spawnTarget(a)
        if wanted and summon(target) then return end
    end
    if a.mode=="escort" and not a.target then
        if not alive(main.ref) then return stop(a,"Нет героя") end
        local gap=a.pos:Distance2D(main.pos)
        if a.rejoin then
            if gap>425 then return move(a,toward(a.pos,main.pos,gap-300),"К герою") end
            a.rejoin=nil
            return stop(a,"Рядом",true)
        end
        local leash=m.escortFarm() and m.readNumber(m.escortRadius,400,1700,1200) or nil
        local returning=a.orders.label=="К герою" and gap>math.min(425,(leash or 650)-70)
        local farm=leash and not Combat.helping(a) and main.dist>m.readNumber(m.guardRadius,300,1600,900)
            and gap<=leash and not returning and a.dist>=650
        if farm and (a.camp or not a.nextCamp or now>=a.nextCamp) then
            scan(a,false)
            if Engine.push.forest(a,main.pos,nil,leash) then return end
            a.nextCamp=a.refresh
        elseif not farm then a.camp,a.nextCamp,a.refresh=nil,nil,nil end
        if gap>math.min(650,leash or 650) or returning or leash and a.dist<650 and gap>425 then
            return move(a,toward(a.pos,main.pos,gap-300),"К герою")
        end
        return stop(a,"Рядом")
    end
    if a.mode=="battle" or a.mode=="escort" and a.target then
        a.stage="fight"
        return Engine.duo.fight(a,a.target)
    end
    if a.mode=="lane" then return Engine.push.lane(a) end
    a.action="Вручную"
end
function Engine.squad.units(w,visit,wide)
    local found={}
    local function add(v)
        if v and not found[v] and alive(v) and E.IsSameTeam(v,hero.ref) and N.GetUnitName(v)==HERO then
            found[v]=true
            local q=pos(v)
            if q and q:Distance2D(w.pos)<850 then visit(v) end
        end
    end
    if NPCs and NPCs.InRadius then
        for _,v in pairs(NPCs.InRadius(w.pos,850,hero.team,ALLY,false,true) or {}) do add(v) end
    end
    if alive(w.source) and E.GetUnitsInRadius then
        for _,v in pairs(E.GetUnitsInRadius(w.source,850,ALLY,false) or {}) do add(v) end
    end
    if Heroes and Heroes.GetAll then
        for _,v in pairs(Combat.heroes()) do add(v) end
    end
    if wide and NPCs and NPCs.GetAll then
        if session.imageWideAt~=session.frameTick or not session.imageWideList then
            session.imageWideAt,session.imageWideList=session.frameTick,NPCs.GetAll() or {}
        end
        for _,v in pairs(session.imageWideList) do add(v) end
    end
end
function Engine.squad.begin(a,ab,before)
    local t=Data.curtime
    a.mantaAt=t
    if not m.images() then return end
    local prev=session.casts[a.ref]
    if prev and t-prev.at<0.42 then
        if validRef(ab) and not validRef(prev.item) then prev.item=ab end
        return prev
    end
    local p=a.pos or pos(a.ref)
    local w={at=t,source=a.ref,item=ab,pos=Vector(p.x,p.y,p.z),count=0,scan=t,
        clock=Combat.clock(t),push=a.mode=="lane",lane=a.fixedLane or a.track}
    if before==true then
        w.old={}
        Engine.squad.units(w,function(v) if N.IsIllusion(v) then w.old[v]=true end end,true)
    elseif type(before)=="table" then w.old=before
    elseif a.mantaWatch and a.mantaWatch.old and t-(a.mantaWatch.sampleAt or 0)<=0.55 then
        w.old=a.mantaWatch.old
    end
    session.casts[a.ref]=w
    return w
end
function Engine.squad.observe(a)
    if not alive(a.ref) or not a.unit or not a.pos then return end
    local ab=findItem(a,"item_manta")
    if not validRef(ab) then a.mantaWatch=nil return end
    local cd=A.GetCooldown(ab) or 0
    local age=A.SecondsSinceLastUse and A.SecondsSinceLastUse(ab)
    local watch=a.mantaWatch
    if not watch or watch.item~=ab or watch.owner~=a.ref then
        watch={item=ab,owner=a.ref,cd=cd,age=age}
        a.mantaWatch=watch
    end
    local used=watch.cd<=0.05 and cd>0.15 or type(age)=="number" and age>=0 and age<=0.17
        and type(watch.age)=="number" and (watch.age<0 or watch.age>age+0.03)
    if used and not session.casts[a.ref] then Engine.squad.begin(a,ab,watch.old) end
    watch.cd,watch.age=cd,age
    if cd<=0.05 and not session.casts[a.ref] and (not watch.sampleAt or now-watch.sampleAt>=0.28) then
        watch.old,watch.sampleAt={},now
        Engine.squad.units({source=a.ref,pos=a.pos},function(v)
            if N.IsIllusion(v) then watch.old[v]=true end
        end,true)
    end
end
function Engine.squad.owned(u)
    if u==hero.ref or u==clone.ref or not alive(u) or not E.IsSameTeam(u,hero.ref)
        or N.GetUnitName(u)~=HERO or not N.IsIllusion(u) then return false end
    local pid=Player.GetPlayerID and hero.player_ref and Player.GetPlayerID(hero.player_ref)
    if not pid or pid<0 then return false end
    if E.IsControllableByPlayer then
        local answer=E.IsControllableByPlayer(u,pid)
        if answer~=nil then return answer end
    end
    if N.IsControllableByPlayer then
        local answer=N.IsControllableByPlayer(u,pid)
        if answer~=nil then return answer end
    end
    return E.GetPlayerOwnerID and E.GetPlayerOwnerID(u)==pid
end
function Engine.squad.attach(u,mod,allowWeak)
    if session.images[u] or session.births[u]==false or not Engine.squad.owned(u) then return end
    mod=mod or N.GetModifier and N.GetModifier(u,"modifier_illusion")
    local caster=mod and Modifier.GetCaster and Modifier.GetCaster(mod)
    local item=mod and Modifier.GetAbility and Modifier.GetAbility(mod)
    if not validRef(item) then item=nil end
    if item and itemName(item)~="item_manta" then return end
    if caster==u or not validRef(caster) then caster=nil end
    local born=mod and Modifier.GetCreationTime and Modifier.GetCreationTime(mod)
    local t=Data.curtime
    local best,min=nil,math.huge
    for src,w in pairs(session.casts) do
        local age=t-w.at
        local d=pos(u):Distance2D(w.pos)
        local created=type(born)=="number" and born>0 and born-w.clock or nil
        local seenAt=session.births[u]
        local sameItem=item and item==w.item
        local fresh=seenAt and seenAt>=w.at-0.13 or created and created>=-0.15 and created<=1.65
            or w.old and not w.old[u] and age<=1.1 and (caster==src or sameItem or not caster and d<465)
        local sourceOK=not caster or caster==src or allowWeak and age>=0.10 and sameItem
            and (caster==hero.ref or caster==clone.ref)
        if fresh and age>=-0.07 and age<=1.65 and w.count<2 and d<760 and sourceOK
            and not (w.old and w.old[u]) and (not created or created>=-0.20 or seenAt and sameItem
                or w.old and age<=1.1) then
            local score=d+age*95-(item and w.item==item and 1200 or 0)
            if score<min then min,best=score,w end
        end
    end
    if not best then return end
    best.count=best.count+1
    local a=best.source==main.ref and main or best.source==clone.ref and clone
    if a and a.pending and a.pending.item=="item_manta" then a.pending.applied=true end
    session.imageSerial=(session.imageSerial or 0)+1
    session.images[u]={ref=u,serial=session.imageSerial,owner=best.source,side=best.count==1 and -1 or 1,
        push=best.push,track=best.lane,born=t,next=0}
    session.births[u]=nil
end
function Engine.squad.spawn(u,mod)
    if not m.images() or session.images[u] or session.births[u]==false or not validRef(u)
        or not E.IsSameTeam(u,hero.ref) or N.GetUnitName(u)~=HERO or u==hero.ref or u==clone.ref then return end
    local src=Modifier.GetCaster and Modifier.GetCaster(mod)
    local ab=Modifier.GetAbility and Modifier.GetAbility(mod)
    local a=src and (src==clone.ref and clone or src==main.ref and main)
    if validRef(ab) and itemName(ab)=="item_manta" then
        -- The illusion modifier may name the original hero even if Double used its own Manta.
        if alive(clone.ref) and findItem(clone,"item_manta")==ab then a,src=clone,clone.ref
        elseif alive(main.ref) and findItem(main,"item_manta")==ab then a,src=main,main.ref end
        if a and not session.casts[src] then Engine.squad.begin(a,ab) end
    end
    if not next(session.casts) then return end
    session.births[u]=Data.curtime
    Engine.squad.attach(u,mod)
end
function Engine.squad.release(u)
    local i=session.images[u]
    if i then i.manual=true
    elseif next(session.casts) and u~=clone.ref and u~=main.ref and alive(u) and N.GetUnitName(u)==HERO then
        session.births[u]=false
    end
end
function Engine.squad.farm(i,claimed)
    local p=i.pos
    if i.target and not seen(i.target) then i.scan=nil end
    if not i.scan or now>=i.scan or p:Distance2D(i.at)>295 then
        i.scan,i.at=now+0.22,Vector(p.x,p.y,p.z)
        local scan=session.imageScan
        if scan and now-scan.at<=0.045 and p:Distance2D(scan.p)<=255 then
            i.localUnits=scan.units
        else
            local units=NPCs and NPCs.InRadius and NPCs.InRadius(p,1680,hero.team,Enum.TeamType.TEAM_BOTH or FOE)
            if units and next(units) then
                i.localUnits=units
                session.imageScan={units=units,p=i.at,at=now}
            else i.localUnits=E.GetUnitsInRadius(i.ref,1425,FOE,false) or {} end
        end
    end
    local best,min=nil,math.huge
    local function consider(v)
        if not seen(v) or E.IsSameTeam(v,hero.ref) or N.IsWaitingToSpawn(v) or Combat.guardedBuilding(v) then return end
        local wave=N.IsLaneCreep(v)
        local siege=not wave and i.push and m.siege() and buildings[E.GetClassName(v)]
        if not wave and not siege and not (m.forest() and neutral(v)) then return end
        local q=pos(v)
        local d=p:Distance2D(q)
        if d>1425 or not Combat.pushPath(p,q) then return end
        if (wave or siege) and m.shots() then
            if session.hits[v] then
                local point=N.GetAttackAnimationTime and N.GetAttackAnimationTime(i.ref) or 0.3
                local rate=N.GetAttackProjectileSpeed and N.GetAttackProjectileSpeed(i.ref) or 0
                local eta=point+delayOut()+math.min(d,625)/(rate>0 and rate or 1000)
                if d>625 then eta=eta+(d-625)/speed(i.ref) end
                if Engine.push.forecast(v,eta-0.045)<=0 then return end
            end
        end
        local score=d+(wave and 0 or siege and (m.readNumber(m.priority,1,3,1)==2 and -1550 or 690) or 2300)
            +((not siege and claimed[v]) and 610 or 0)-(i.target==v and 220 or 0)
        if score<min then best,min=v,score end
    end
    for _,v in pairs(i.localUnits) do consider(v) end
    if best then claimed[best]=true end
    return best
end
function Engine.squad.move(i,q,advance,target)
    local p=i.pos
    if not q or p:Distance2D(q)<45 or not Combat.pushPath(p,q) then return false end
    local kind=advance and O.DOTA_UNIT_ORDER_ATTACK_MOVE or O.DOTA_UNIT_ORDER_MOVE_TO_POSITION
    local stalled=false
    if i.point and i.target==target and i.kind==kind then
        local gap=p:Distance2D(i.point)
        if not i.moveGap or gap<i.moveGap-24 then i.moveGap,i.moveAt=gap,now end
        stalled=gap>100 and i.moveAt and now-i.moveAt>0.56 and not (advance and N.IsAttacking(i.ref))
        if not stalled and (now<i.next or (N.IsRunning(i.ref) or advance and N.IsAttacking(i.ref)) and
            (i.point:Distance2D(q)<115 or advance and gap>280)) then return true end
    end
    if stalled or not clear(p,q) then
        local endPoint=not stalled and walkableLead(p,q,math.min(780,p:Distance2D(q)))
        if endPoint and endPoint:Distance2D(p)>150 and clear(p,endPoint) then q=endPoint
        else
            local step
            if not stalled and GridNav and GridNav.BuildPath then
                for _,v in ipairs(GridNav.BuildPath(p,q,false) or {}) do
                    local gap=p:Distance2D(v)
                    if gap>55 then
                        local nextPoint=gap>780 and toward(p,v,780) or v
                        if clear(p,nextPoint) and Combat.pushPath(p,nextPoint) then step=nextPoint
                        elseif step then break end
                        if gap>780 then break end
                    end
                end
            end
            if not step then
                local delta=q-p
                local angle=(math.atan2 or math.atan)(delta.y,delta.x)
                local dist=math.min(385,p:Distance2D(q))
                local best
                for _,turn in ipairs({0.52,-0.52,0.96,-0.96,1.4,-1.4,2.1,-2.1}) do
                    local test=ground(p+Vector(math.cos(angle+turn)*dist,math.sin(angle+turn)*dist,0))
                    if clear(p,test) and Combat.pushPath(p,test) and (not GridNav or not GridNav.IsTraversable or GridNav.IsTraversable(test)) then
                        if not best or test:Distance2D(q)<best:Distance2D(q) then best=test end
                    end
                end
                step=best
            end
            if not step then i.retryAt=now+0.14 return false end
            q=step
        end
    end
    if not order(i,kind,nil,q) then i.retryAt=now+0.1 return false end
    i.point,i.kind,i.next,i.target=Combat.snapshot(q),kind,now+0.22,target
    i.moveGap,i.moveAt=p:Distance2D(q),now
    return true
end
function Engine.squad.act(i,a,target,fighting)
    local u,p=i.ref,i.pos
    if target then
        local d=p:Distance2D(pos(target))
        local r=rules.get_attack_range and rules.get_attack_range(u) or a and a.range or 625
        if type(r)~="number" or r<100 or r>2500 then r=a and a.range or 625 end
        if type(r)~="number" or r<100 then r=625 end
        if i.target==target and not i.point then
            local attacking=N.IsAttacking(u) and (not N.GetAttackTarget or N.GetAttackTarget(u)==target)
            if attacking and d<=r+35 or now<i.next and (d<=r+35 or now<i.next-0.33) then return end
        end
        if d<=r and (Combat.canAttack(u,target) or d<=r-20 and Combat.attackable(u,target)) then
            if order(i,O.DOTA_UNIT_ORDER_ATTACK_TARGET,target) then
                i.point,i.target,i.kind,i.next=nil,target,nil,now+0.46
            else i.retryAt=now+0.1 end
            return
        end
        local q=pos(target)
        if fighting and m.interceptImage() and N.IsRunning(target) then
            local lead=math.min(0.7,math.max(0,d-r)/speed(u)+delayOut())
            local pred=Combat.predict(i,target,lead,0)
            if pred and pred:Distance2D(q)<460 and clear(q,pred) then q=pred end
        end
        local point=toward(q,p,math.min(r*0.73,d*0.7))
        if fighting and m.interceptImage() and d>r+90 then
            local off=math.min(140,d*0.13)*i.side/math.max(1,p:Distance2D(q))
            local side=ground(Vector(point.x-(q.y-p.y)*off,point.y+(q.x-p.x)*off,point.z))
            if clear(p,side) and Combat.pushPath(p,side) then point=side end
        end
        if not Engine.squad.move(i,point,false,target) and d<=r+65 and Combat.attackable(u,target)
            and Combat.pushPath(p,pos(target)) and now>=(i.next or 0) then
            if order(i,O.DOTA_UNIT_ORDER_ATTACK_TARGET,target) then i.point,i.target,i.kind,i.next=nil,target,nil,now+0.32 end
        end
    elseif i.push and m.split() and m.continueImages() then
        local q=forward(i)
        if p:Distance2D(Combat.enemyWell())<1750 or not Combat.pushPath(p,q) then
            if i.kind or i.target then order(i,O.DOTA_UNIT_ORDER_HOLD_POSITION) i.point,i.kind,i.target=nil,nil,nil end
        else Engine.squad.move(i,q,true) end
    elseif a and a.pos:Distance2D(p)>425 then
        Engine.squad.move(i,toward(a.pos,p,230))
    elseif i.target and (not seen(i.target) or not a or a.target~=i.target) then
        order(i,O.DOTA_UNIT_ORDER_HOLD_POSITION)
        i.point,i.kind,i.target=nil,nil,nil
    end
end
function Engine.squad.command(i,selected,claimed)
    local u=i.ref
    if i.manual or selected==u or i.retryAt and now<i.retryAt then return end
    if not Engine.squad.owned(u) then return end
    local a=i.owner==main.ref and main or i.owner==clone.ref and clone
    if i.detached and (not m.continueImages() or not m.split()) then i.detached=nil end
    if i.detached or a and not alive(a.ref) then a=nil end
    if a and a.mode=="lane" then i.push,i.track,i.fixedLane=true,a.fixedLane or a.track or i.track,a.pin
    elseif a and a.mode=="escort" then i.push=false end
    i.pos=pos(u)
    local t=i.target
    if not t and i.kind==O.DOTA_UNIT_ORDER_ATTACK_MOVE and N.GetAttackTarget then t=N.GetAttackTarget(u) end
    if t and seen(t) and (reflect(t) or Combat.guardedBuilding(t) or has(t,"modifier_item_aeon_disk_buff") or not Combat.pushPath(i.pos,pos(t))) then
        if order(i,O.DOTA_UNIT_ORDER_HOLD_POSITION) then
            i.point,i.kind,i.target=nil,nil,nil
            i.avoid=t
        end
        return
    end
    if i.avoid and (not seen(i.avoid) or not (reflect(i.avoid) or Combat.guardedBuilding(i.avoid)
        or has(i.avoid,"modifier_item_aeon_disk_buff")) or pos(i.avoid):Distance2D(i.pos)>1100) then i.avoid=nil end
    local partner=not i.detached and not a and (alive(clone.ref) and clone or alive(main.ref) and main)
    local owner=a or partner
    t=owner and owner.target or nil
    if t and m.adaptive() and seen(t) and #session.shots>0 and Combat.shotComing(t)
        and not N.IsChannellingAbility(t) then return end
    if t and (not seen(t) or reflect(t) or Engine.duo.window(t) or has(t,"modifier_item_aeon_disk_buff")) then
        if i.target or i.kind==O.DOTA_UNIT_ORDER_ATTACK_MOVE then
            order(i,O.DOTA_UNIT_ORDER_HOLD_POSITION)
            i.target,i.kind,i.point=nil,nil,nil
        end
        return
    end
    if not t and a and a.mode=="rally" and alive(main.ref) then
        local gap=i.pos:Distance2D(main.pos)
        if gap>415 then Engine.squad.move(i,toward(i.pos,main.pos,gap-245),false)
        elseif i.target or i.kind then
            if order(i,O.DOTA_UNIT_ORDER_HOLD_POSITION) then i.point,i.kind,i.target=nil,nil,nil end
        end
        return
    end
    if not t and a and a.mode=="lane" and m.split() and m.siegeSplit() and i.side==1 and a.orders.kind=="attack" then
        local building=a.orders.target
        if seen(building) and buildings[E.GetClassName(building)] and hp(building)>24 and not Combat.guardedBuilding(building) then
            local best,min=nil,950
            for _,creep in pairs(a.siegeWave or {}) do
                if seen(creep) and not Combat.guardedBuilding(creep) then
                    local d=pos(creep):Distance2D(i.pos)
                    if d<min and Combat.pushPath(i.pos,pos(creep)) then best,min=creep,d end
                end
            end
            if best then t=best claimed[t]=true end
        end
    end
    if not t and a and not Combat.helping(a) and a.orders.kind=="attack" then
        local v=a.orders.target
        if seen(v) and (buildings[E.GetClassName(v)] or not m.split() and (N.IsLaneCreep(v) or neutral(v))) then t=v end
    end
    if t and not seen(t) then t=nil end
    if t and session.hits[t] and m.shots() and buildings[E.GetClassName(t)] and Engine.push.forecast(t,0.42)<=0 then t=nil end
    local fight=t and owner and owner.target==t
    if t and (E.IsSameTeam(t,u) or Combat.guardedBuilding(t) or reflect(t)
        or fight and not safeTarget(t) or not Combat.pushPath(i.pos,pos(t))) then t=nil end
    if t and i.pos:Distance2D(pos(t))>2400 then
        if fight and a and not a.autofight and a.mode=="battle" then
            local point=toward(i.pos,pos(t),1800)
            if Engine.squad.move(i,point,false,t) then return end
        end
        t=nil
    end
    if not t and a and a.pin and i.push and project(i.pos,a.pin,a.pin).gap>1400 then
        i.fixedLane=a.pin
        if Engine.squad.move(i,forward(i),false) then return end
    elseif a and not a.pin and not i.detached then i.fixedLane=nil end
    if not t and m.split() then
        t=Engine.squad.farm(i,claimed)
        fight=false
    end
    if not t and i.avoid then return end
    Engine.squad.act(i,a,t,fight)
end
function Engine.squad.stop()
    for u,i in pairs(session.images) do
        if not i.manual and (i.kind or i.target) and Engine.squad.owned(u) and not N.IsChannellingAbility(u) then
            order(i,O.DOTA_UNIT_ORDER_HOLD_POSITION)
        end
    end
    session.casts,session.images,session.births={},{},{}
end
function Engine.squad.update()
    local casts,images=session.casts,session.images
    if not m.images() then
        if next(casts) or next(images) then Engine.squad.stop() end
        return
    end
    for src,w in pairs(casts) do
        if now-w.at>1.65 or w.count>=2 then casts[src]=nil
        elseif now>=w.scan then
            w.scan=now+(now-w.at<0.45 and 0.065 or 0.12)
            local wide=not w.wideAt or now-w.wideAt>=0.28
            if wide then w.wideAt=now end
            Engine.squad.units(w,Engine.squad.attach,wide)
            -- Modifier event can precede IsIllusion / IsAlive. Retry the recorded entity.
            for u,at in pairs(session.births) do
                if type(at)=="number" and now-at<=1.65 and validRef(u) then Engine.squad.attach(u) end
            end
            -- Only consider contradictory caster metadata after giving normal births priority.
            if w.count<2 and now-w.at>=0.10 then
                for u,at in pairs(session.births) do
                    if type(at)=="number" and now-at<=1.65 and validRef(u) then Engine.squad.attach(u,nil,true) end
                end
            end
        end
    end
    if not next(casts) and next(session.births) then session.births={} end
    if not next(images) then session.imageScan=nil return end
    local selected=Player.GetSelectedUnits and Player.GetSelectedUnits(hero.player_ref)
    local single=selected and #selected==1 and selected[1]
    local claimed={}
    if clone.orders.target then claimed[clone.orders.target]=true end
    if main.orders.target then claimed[main.orders.target]=true end
    local batch={}
    for u,i in pairs(images) do
        if not alive(u) or not N.IsIllusion(u) or not E.IsSameTeam(u,hero.ref) then images[u]=nil
        elseif not i.manual and single~=u then
            local n=#batch+1
            while n>1 and batch[n-1].serial>i.serial do
                batch[n]=batch[n-1]
                n=n-1
            end
            batch[n]=i
        end
    end
    for _,i in ipairs(batch) do
        Engine.squad.command(i,single,claimed)
    end
end
function Engine.duo.confirmedHex(a)
    local p,u=a.pending,a.target
    if not p or p.sent~=now or p.item~="item_sheepstick" or p.target~=u or not u
        or not a.follow or a.follow.u~=u or not a.thornEnabled or not m.burst() or not m.quick()
        or not N.GetModifier or not Modifier.GetCaster or not validRef(p.ref)
        or (A.GetCooldown(p.ref) or 0)<=0 or (A.GetCastPoint(p.ref) or 0)>0
        or not alive(a.ref) or not seen(u) or Combat.helping(a) then return end
    local mod=N.GetModifier(u,"modifier_sheepstick_debuff")
    if not mod or Modifier.GetCaster(mod)~=a.ref then return end
    if Modifier.GetAbility and Modifier.GetAbility(mod)~=p.ref then return end
    if busy(a) or not safeTarget(u) or reflect(u) or protected(u) or not rules.can_combo(a.unit)
        or Combat.waitInvis(a) or Combat.shotComing(u) then return end
    local thorn=findItem(a,THORN)
    if not validRef(thorn) then return end
    local mana=N.GetMana and N.GetMana(a.ref)
    if type(mana)~="number" or not A.GetManaCost or mana<(A.GetManaCost(thorn) or 0) then return end
    if a.execReady then a.execReady[thorn]=nil end
    if Combat.thorn(a,u,false) then a.follow=nil end
end
-- A second command is allowed only after a fresh server-visible use, never on a guess.
function Engine.duo.advance(a,p)
    if not session.immediate or (a.mode~="battle" and a.mode~="escort") or not p or p.sent~=now
        or not a.target or p.origin or p.link or p.volley or p.phase or a.teleport or Combat.helping(a)
        or a==clone and session.manual or a==main and session.yieldMain then return end
    local id=p.item
    local selfBuff=id=="item_black_king_bar" or id=="item_satanic" or id=="item_mjollnir" or id=="item_shivas_guard"
    local instantTarget=controlItems[id] or id==THORN or id=="item_orchid" or id=="item_nullifier"
        or id=="item_diffusal_blade" or id=="item_disperser" or id==ETHEREAL
        or id=="item_spirit_vessel" or id=="item_urn_of_shadows"
        or type(id)=="string" and (id=="item_dagon" or id=="item_dagon_upgraded" or id:match("^item_dagon_%d+$"))
    if selfBuff then
        if p.target and p.target~=a.ref then return end
    elseif p.spell then
        local spellName=itemName(p.ref)
        if not (p.spawn and spellName==D or spellName==W and p.routeTarget==a.target
            or spellName==Q and p.target==a.target or spellName==F and p.routeTarget==a.target) then return end
    elseif p.target~=a.target or not instantTarget then return end
    if id=="item_sheepstick" and a.follow then return end
    if not validRef(p.ref) or not A.SecondsSinceLastUse or not A.GetCastPoint or A.GetCastPoint(p.ref)~=0
        or (A.GetCooldown(p.ref) or 0)<=0 or A.IsInAbilityPhase(p.ref) or not alive(a.ref) or N.IsChannellingAbility(a.ref) then return end
    local age=A.SecondsSinceLastUse(p.ref)
    if type(age)~="number" or age<0 or age>0.012 or type(p.previousUse)~="number"
        or p.previousUse>=0 and p.previousUse<=age then return end
    local mana=N.GetMana and N.GetMana(a.ref)
    if not safeTarget(a.target) or reflect(a.target) or protected(a.target) or Combat.waitInvis(a)
        or type(mana)~="number" or mana<1 or not rules.can_combo(a.unit) then return end
    -- Re-enter the same priority order only on verified fresh use. busy() consumes the confirmation.
    a.stage="advance"
    a.manaFrame,a.confirmedMana=session.frameTick,mana
    a.execFrame=nil
    Engine.decide(a)
    return true
end
function Engine.execute(a)
    if a==clone then
        rules.override_ui,rules.override_my_data=m.double.items,copy
        if a.target~=focus.ref then setFocus(a.target) end
    end
    if a.target and seen(a.target) then
        if a.target~=focus.ref then setFocus(a.target) end
        focus.distance=a.pos:Distance2D(pos(a.target))
    end
    local pendingStop=a.stopWhenIdle
    a.stopWhenIdle=nil
    Engine.decide(a)
    if session.immediate then
        local limit=math.floor(m.readNumber(m.rageOrders,2,4,3))
        for _=2,limit do
            local p=a.pending
            if not p or p.sent~=now then break end
            if a.follow then Engine.duo.confirmedHex(a) end
            if p==a.pending and not Engine.duo.advance(a,p) then break end
            -- Stop on no new cast, movement, or a command that still needs confirmation.
            if not a.pending or a.pending==p then break end
        end
    end
    if pendingStop and a.mode=="manual" and not (a==clone and session.manual or a==main and session.yieldMain)
        and not a.orders.kind and not Combat.helping(a) then
        if a.pending or a.teleport or N.IsChannellingAbility(a.ref) or has(a.ref,"modifier_teleporting")
            or a.action~="Вручную" then
            a.stopWhenIdle=true
        else
            if not stop(a,"Вручную",true) then a.stopWhenIdle=true end
            if a.orders.kind~="stop" then a.stopWhenIdle=true end
        end
    end
end
local function dispatchActor(a)
    session.issuing=true
    local dev=session.telemetry
    local started=dev and dev.clock and dev.clock()
    Engine.actor=a
    a.stage="execute"
    Engine.execute(a)
    Engine.actor=nil
    if started then
        local key=a==main and "main" or "double"
        dev[key]=dev[key]*0.92+math.max(0,dev.clock()-started)*80
    end
    if dev and a.logged~=a.action then
        a.logged=a.action
        Combat.history(a,a.action)
    end
    session.issuing=false
    rules.override_ui,rules.override_my_data=nil,nil

end
local function captured()
    return Input.IsInputCaptured and Input.IsInputCaptured() or Menu and Menu.IsOpened and Menu.IsOpened()
end
local function matches(bind,key)
    local ref=bind.ref or bind
    local primary,secondary
    if type(ref.Buttons)=="function" then primary,secondary=ref:Buttons()
    elseif type(ref.Get)=="function" then primary,secondary=ref:Get(0),ref:Get(1)
    else return false end
    if not primary or primary==0 or primary==Enum.ButtonCode.KEY_NONE then return false end
    if not secondary or secondary==0 or secondary==Enum.ButtonCode.KEY_NONE then return key==primary end
    if key~=primary and key~=secondary then return false end
    return Input.IsKeyDown and Input.IsKeyDown(key==primary and secondary or primary,true)
end
function Combat.release()
    if session.lock then session.released=true end
    session.lock,session.presses,session.request,session.marker=nil,nil,nil,nil
end
function Combat.pickLock(a,solo,automatic)
    if not session.cursorAvailable then return end
    local old=session.lock
    local current=old and old.u
    local used=old and old.solo==solo and old.used or {}
    local cursor=Input.GetWorldCursorPos and Input.GetWorldCursorPos()
    local radius=m.readNumber(m.cursorRadius,100,1200,350)
    local mode=m.readNumber(m.lockPick,1,3,1)
    if automatic and mode==2 then return end
    local reach=m.readNumber(m.comboRange,2100,24000,8000)
    local best,min,other,alt,explicit,explicitGap=nil,math.huge,nil,math.huge,nil,math.huge
    local function lower(v,score,prior,value)
        if score~=value then return score<value end
        if v==prior then return false end
        if E.GetIndex and prior then
            local i,j=E.GetIndex(v),E.GetIndex(prior)
            if type(i)=="number" and type(j)=="number" then return i<j end
        end
        return false
    end
    for _,v in ipairs(Combat.distant(a)) do
        if safeTarget(v) and N.IsKillable(v) and not reflect(v) and not has(v,"modifier_invulnerable")
            and (not old or old.solo~=solo or v~=current) then
            local p=pos(v)
            local d=a.pos:Distance2D(p)
            local gap=cursor and cursor:Distance2D(p) or math.huge
            local under=mode~=3 and not automatic and gap<=radius
            if under or mode~=2 and d<=reach then
                local score=under and gap or radius+d
                if lower(v,score,other,alt) then other,alt=v,score end
                if under and lower(v,gap,explicit,explicitGap) then explicit,explicitGap=v,gap end
                if not used[v] and lower(v,score,best,min) then best,min=v,score end
            end
        end
    end
    -- Moving the cursor onto a previously chosen enemy starts a fresh selection cycle.
    -- Repeated key presses at the same location still cycle through candidates.
    local moved=cursor and old and old.cursor and cursor:Distance2D(old.cursor)>math.max(75,radius*0.32)
    if explicit and (mode==2 or moved and explicitGap<radius*0.68) then
        best=explicit
        if mode==2 then used={} end
    end
    if not best and other then best,used=other,{} end
    if not best then return end
    used[best]=true
    if old and not old.solo and solo then session.released=true end
    if a==main and not solo then main.cancelSearch=nil end
    session.lock={u=best,solo=solo,used=used,seen=now,leash=math.max(reach,a.pos:Distance2D(pos(best)))+500,
        cursor=cursor and Combat.snapshot(cursor) or nil,waiting=solo and a==main and now+1.6 or nil}
    session.manual,session.block=nil,nil
    if main.volley and main.volley.target~=best and not solo then main.volley=nil end
    if clone.volley and clone.volley.target~=best and (solo or m.help()) then clone.volley=nil end
    return true
end
function Combat.lockInput(both,solo,live,heroAlive,keyboard)
    local presses=session.presses
    session.presses=nil
    local selection=m.readNumber(m.selection,1,6,1)
    if session.lastSelection~=selection then
        if session.lock then Combat.release() end
        session.lastSelection,session.fixedKey,session.releaseKeys,session.fixedSeeking=selection,nil,nil,nil
    end
    if selection~=5 and selection~=6 then
        if session.lock then Combat.release() end
        session.mainDown,session.soloDown=both,solo
        return both,solo
    end
    local primary,secondary=both and not session.mainDown,solo and not session.soloDown
    session.mainDown,session.soloDown=both,solo
    if not keyboard or m.unlock:down_once() then
        session.releaseKeys,session.fixedSeeking=true,nil
        Combat.release()
        return false,false
    end
    if session.releaseKeys then
        if (both or solo) and not presses then return false,false end
        session.releaseKeys=nil
    end
    if selection==6 then
        local key=solo and "solo" or both and "main" or nil
        if not key then
            session.fixedKey,session.fixedSeeking=nil,nil
            if session.lock then Combat.release() end
            return false,false
        end
        if session.fixedKey~=key or session.fixedSeeking then
            if session.lock then Combat.release() end
            session.fixedKey=key
            presses={key}
        elseif not session.lock then return false,false end
    elseif not presses and (primary or secondary) then presses={secondary and "solo" or "main"} end
    if presses then
        for _,name in ipairs(presses) do
            if name=="main" and heroAlive then Combat.pickLock(main,false)
            elseif name=="solo" or name=="main" and not heroAlive and live then
                if live then Combat.pickLock(clone,true)
                elseif heroAlive and m.spawn() and spell(main,D) then Combat.pickLock(main,true) end
            end
        end
    end
    local lock=session.lock
    if selection==6 then session.fixedSeeking=not lock end
    if not lock then return false,false end
    if lock.solo and live then
        if lock.owner and lock.owner~=clone.ref then Combat.release() return false,false end
        lock.waiting,lock.owner=nil,clone.ref
    end
    local a=lock.solo and live and clone or main
    local u=lock.u
    if not alive(u) and m.lockNext() and (lock.solo and live or not lock.solo and heroAlive) then
        if Combat.pickLock(a,lock.solo,true) then
            lock=session.lock
            if lock.solo and live then lock.owner=clone.ref end
            u=lock.u
        end
    end
    if not alive(u) or a==main and not heroAlive or lock.solo and not live and (not lock.waiting or now>lock.waiting) then
        Combat.release()
        return false,false
    end
    if not seen(u) then
        local grace=m.readNumber(m.lockFog,0,5,3)
        if grace<=0 or now-lock.seen>grace or lock.waiting then Combat.release() return false,false end
        return not lock.solo,lock.solo,nil
    end
    local transient=Engine.duo.window(u) or has(u,"modifier_manta_phase") or has(u,"modifier_item_manta_phase")
    if not safeTarget(u) or not N.IsKillable(u) and not transient or a.pos:Distance2D(pos(u))>lock.leash then
        Combat.release()
        return false,false
    end
    lock.seen=now
    return not lock.solo,lock.solo,u
end
local function comboKey(e)
    if not e or not e.key or not Enum.EKeyEvent or not Enum.ButtonCode then return true end
    local key=e.key
    if e.event==Enum.EKeyEvent.EKeyEvent_KEY_UP then
        if session.keyed then session.keyed[key]=nil end
        if held[key] then held[key]=nil return false end
        return true
    end
    if e.event~=Enum.EKeyEvent.EKeyEvent_KEY_DOWN then return true end
    if not m.on() or captured() then return true end
    if held[key] then return false end
    local name=matches(m.main,key) and "main" or matches(m.clone,key) and "solo"
    if not name then return true end
    local mouse=key==Enum.ButtonCode.KEY_MOUSE1 or key==Enum.ButtonCode.KEY_MOUSE2
    session.keyed=session.keyed or {}
    -- Only a rising edge is a tap. OS key-repeat cannot change a lock or extend a tap.
    if not session.keyed[key] then
        session.keyed[key]=true
        if m.readNumber(m.selection,1,6,1)==5 then
            session.presses=session.presses or {}
            session.presses[#session.presses+1]=name
        else
            session.taps=session.taps or {}
            session.taps[name]=Data.curtime
        end
    end
    if not mouse and m.exclusive() then held[key]=name return false end
    return true
end
local function comboDown(bind)
    local name=bind==m.main and "main" or "solo"
    local tap=session.taps and session.taps[name]
    if session.taps then session.taps[name]=nil end
    if bind:down() or tap and now>=tap and now-tap<=0.2 then return true end
    if not m.exclusive() then return false end
    for key,action in pairs(held) do
        if action==name and matches(bind,key) then return true end
    end
    return false
end
function Combat.classify(a)
    local u=a.target
    if Combat.helping(a) then return "Помощь" end
    if not u or not m.adaptive() then return end
    local d=a.pos:Distance2D(pos(u))
    if N.IsChannellingAbility(u) then return "Сбить каст" end
    if d<=a.range and Combat.health(u)<=damage(a,u) and Combat.canAttack(a.ref,u) then return "Добить" end
    if a.counter and a.counter.u==u then return "Ответ" end
    if d>a.range+120 then return "Погоня" end
    if N.IsAttacking(u) and d<a.range*0.42 and m.kite() then return "Кайт" end
    if (session.hard[u] or -math.huge)>now or has(u,SILENCE) then return "Контроль" end
    if N.IsRunning(u) then return "Перехват" end
    return "Прокаст"
end
function Combat.prepareFight(a)
    a.partner,a.longChase=nil,nil
    if a.follow and (a.follow.u~=a.target or now>a.follow.untilTime or not m.burst()) then a.follow=nil end
    if not a.target then a.strategyName=nil return end
    a.longChase=a.mode=="battle" and a.dist>1650 and not a.volley and seen(a.target)
        and a.pos:Distance2D(pos(a.target))>math.max(2400,a.range+1400)
    if a.longChase and m.adaptive() then a.strategyName="Погоня" end
    local mate=a==clone and main or clone
    if mate.target==a.target and alive(mate.ref) and not Combat.helping(mate) then a.partner=mate end
end
function Combat.arriving(u,window,source)
    if #session.shots==0 or not seen(u) then return 0 end
    local sum=0
    for _,shot in ipairs(session.shots) do
        if shot.target==u and (not source or shot.source==source) and shot.land>now and shot.land<=now+window then
            sum=sum+shot.damage
        end
    end
    return sum
end
function Combat.shotComing(u)
    local total=Combat.arriving(u,0.32)
    return total>0 and total>=Combat.health(u)
end
function Engine.duo.followShot(a,u)
    if not a.partner or a.partner.target~=u or not m.pairShot() or not m.followShot()
        or not a.partner.shot or a.partner.shot~=u or (a.partner.nextAttack or 0)<=now
        or N.IsRunning(u) and Combat.heldTime(u)<0.35 or Combat.inTransit(a,u) then return false end
    local hp=Combat.readHealth(u)
    if not hp then return false end
    local hit=Engine.duo.finish(a,u)
    if hit<=0 or hit>=hp then return false end
    local flying=Combat.arriving(u,0.36,a.partner.ref)
    if flying<=0 or flying>=hp or hit+flying<hp+math.max(7,hp*0.045) then return false end
    a.strategyName="Дострел"
    return attack(a,u,"Добивание")
end
function Combat.consumeImpact(hits,source,target,clock)
    local pick,delta=nil,math.huge
    for i,hit in ipairs(hits) do
        if hit.source==source and (not target or hit.target==target) and hit.land<=clock+0.2 then
            local gap=math.abs(hit.land-clock)
            if gap<delta then pick,delta=i,gap end
        end
    end
    if pick then table.remove(hits,pick) return true end
    return false
end
function Combat.inherit(a,interrupt,solo)
    if interrupt or session.manual or session.block or session.paused then
        session.deathTarget,session.fightUntil=nil,nil
        return
    end
    if session.lock or solo then session.deathTarget=nil return end
    if session.released then session.deathTarget=nil session.fightUntil=now+0.3 return end
    local old=session.deathTarget
    local viable=old and Combat.availableEnemy(old) and not reflect(old)
        and a.pos:Distance2D(pos(old))<=math.min(m.readNumber(m.comboRange,2100,24000,8000),Engine.duo.reach(a))
    local nearby=Combat.encounter(a,true)
    if viable and Combat.pushPath(a.pos,pos(old)) and (not nearby or reflect(nearby)
        or a.pos:Distance2D(pos(old))<=a.range+275 and not N.IsChannellingAbility(nearby)) then
        nearby=old
    end
    session.deathTarget=nearby
    if nearby then
        session.fightUntil=now+0.85
        a.pursuit,a.ignored,a.deathGiftUntil=nil,nil,nil
    end
end
function Combat.returnTime(a,t)
    if not session.manual or not a.manualAt or not m.returnEscort() then return end
    local delay=math.min(10,math.max(1,math.floor((tonumber(m.readNumber(m.returnDelay,1,10,5)) or 5)+0.5)))
    return math.max(0,math.min(delay,a.manualAt+delay-t)),delay
end
function Combat.manualReturn(a,heroAlive,toggle)
    local idle=m.readNumber(m.idle,1,3,1)
    if toggle or a.returnMode and (a.returnMode~=idle or not m.returnEscort()) then
        a.returnMode,a.rejoin=nil,nil
    end
    if not session.manual or toggle then a.manualAt=nil end
    if Combat.returnTime(a,now)==0
        and not session.block and not Combat.helping(a) then
        session.manual,session.paused,session.auto=nil,nil,false
        a.manualAt,a.returnMode,a.rejoin=nil,idle,true
    end
    if a.returnMode and heroAlive then return 1 end
    return idle
end
function Engine.sense()
    if not m.on() or not hero.ref or not hero.ability_by_name then
        if session.enabled then
            if hero.ref and hero.ref==session.owner and hero.player_ref then
                for _,a in ipairs({main,clone}) do
                    local kind=a.orders.kind
                    local manual=a==clone and session.manual or a==main and session.yieldMain
                    if (kind=="move" or kind=="attack") and not manual and alive(a.ref) and not a.pending
                        and not a.teleport and not N.IsChannellingAbility(a.ref) and not has(a.ref,"modifier_teleporting") then
                        stop(a,"Готов")
                    end
                end
                Engine.squad.stop()
            end
            Engine.hud.savePanel()
            panel.captured=nil
            reset()
        end
        return
    end
    local t=Data.curtime
    if type(t)~="number" or not (t>-math.huge and t<math.huge) then return end
    if hero.ref~=session.owner or now and t<now then reset() end
    now=t
    session.frameTick=(session.frameTick or 0)+1
    session.rage=m.readNumber(m.tempo,1,2,1)==1
    session.fastWave=session.rage and m.pushTempo()
    session.immediate=session.rage and m.instant()
    session.enabled,session.sentUnits,session.request=true,false,nil
    session.checking,session.safe,session.visibility,session.barriers,session.nearRows=true,{},{},{},{}
    if not session.modRows or session.frameTick%120==0 then session.modRows={} end
    frameMods,modTick=session.modRows,session.frameTick
    session.visibleAt,session.heroListAt=nil,nil
    if m.debug() then
        if not session.telemetry then session.telemetry={clock=os and os.clock,main=0,double=0,retries=0,history={}} end
    else session.telemetry=nil end
    for i=#session.shots,1,-1 do
        local shot=session.shots[i]
        if now>=shot.land or not alive(shot.target) then table.remove(session.shots,i) end
    end
    if not session.cleanup or now>=session.cleanup then
        session.fieldParams=nil
        for ab,untilTime in pairs(main.retry) do if untilTime<=now then main.retry[ab]=nil end end
        for ab,untilTime in pairs(clone.retry) do if untilTime<=now then clone.retry[ab]=nil end end
        for u,v in pairs(session.marks) do
            if not alive(u) or v.expires and now>=v.expires then session.marks[u]=nil
            elseif v.active and seen(u) and not has(u,SILENCE) then Combat.markEvent(u,false) end
        end
        for u,t in pairs(session.ethereal) do if now>=t or not alive(u) then session.ethereal[u]=nil end end
        for u,row in pairs(session.itemFlights or {}) do
            for id,t in pairs(row) do if now>=t then row[id]=nil end end
            if not alive(u) or not next(row) then session.itemFlights[u]=nil end
        end
        for u,s in pairs(session.defenses) do if not s.at or now-s.at>3 or not alive(u) then session.defenses[u]=nil end end
        for u,hits in pairs(session.hits) do
            for i=#hits,1,-1 do if now>=hits[i].land then table.remove(hits,i) end end
            if #hits==0 or not alive(u) then session.hits[u]=nil end
        end
        for u,t in pairs(session.holds) do if now>=t or not alive(u) then session.holds[u]=nil end end
        for u,t in pairs(session.hard) do
            if now>=t or not alive(u) then session.hard[u],session.hexLocks[u]=nil,nil end
        end
        if session.pikeClaims then
            for u,mark in pairs(session.pikeClaims) do if mark.expires<=now or not alive(u) then session.pikeClaims[u]=nil end end
        end
        for u,t in pairs(session.links) do if now>=t or not alive(u) then session.links[u]=nil end end
        if session.controlEvents then
            for u,row in pairs(session.controlEvents) do
                if not alive(u) then session.controlEvents[u]=nil
                else
                    for mod,entry in pairs(row) do if entry.ends<=now then row[mod]=nil end end
                    if not next(row) then session.controlEvents[u]=nil end
                end
            end
        end
        session.cleanup=now+2
    end
    Engine.phase="discover"
    local live=discover()
    local heroAlive=alive(hero.ref)
    Engine.phase="hero.prepare"
    if heroAlive then prepare(main) else main.ref=hero.ref end
    if live then
        Engine.phase="clone.prepare"
        prepare(clone)
        Engine.push.watch()
        clone.reach=attackReach(clone)
    end
    Engine.phase="zones"
    updateFields()
    for u,z in pairs(session.sparks) do
        if now>=z.timeout or not validRef(u) then session.sparks[u],session.orderedSparks=nil,nil end
    end
    local frame=session.frame or {}
    frame.live,frame.heroAlive=live,heroAlive
    session.frame=frame
    return frame
end
function Engine.readInput(frame)
    local live,heroAlive=frame.live,frame.heroAlive
    local keyboard=not captured()
    if not keyboard then
        if next(held) then held={} end
        session.taps,session.presses,session.keyed=nil,nil,nil
    end
    session.cursorAvailable=keyboard and not panel.active and not panel.captured
    local both=keyboard and heroAlive and comboDown(m.main)
    local solo=keyboard and comboDown(m.clone)
    local deathMode=m.readNumber(m.afterDeath,1,3,1)
    if heroAlive and session.wasAlive==false and live and deathMode==1 and m.keepBattle() and clone.mode=="battle" then
        session.finishEnemy,session.finishDeadline=clone.target,now+3
    end
    frame.handoff=nil
    if session.yieldMain then
        local handoff=session.handoff
        if not heroAlive or keyboard and not both then session.yieldMain=nil end
        local cursor=handoff and session.cursorAvailable and m.readNumber(m.selection,1,6,1)==3 and Input.GetWorldCursorPos()
        if handoff and live and heroAlive and both and not solo and m.help() and m.adaptive() and m.passCombo()
            and handoff.owner==clone.ref and not session.manual and not session.block
            and m.readNumber(m.selection,1,6,1)==handoff.selection and safeTarget(handoff.u)
            and (N.IsKillable(handoff.u) or Engine.duo.window(handoff.u))
            and clone.pos:Distance2D(pos(handoff.u))<=m.readNumber(m.comboRange,2100,24000,8000)
            and (m.readNumber(m.selection,1,6,1)~=3 or not session.cursorAvailable or cursor and cursor:Distance2D(pos(handoff.u))<=m.readNumber(m.cursorRadius,100,1200,350)) then
            frame.handoff=handoff.u
        else session.handoff=nil end
        both=false
    end
    if heroAlive or not live or deathMode~=1 then session.deathTarget=nil end
    if not heroAlive and live then
        if session.wasAlive~=false then clone.deathGiftUntil=now+4 end
        if session.wasAlive and deathMode~=3 and not session.manual then
            session.block,session.paused=nil,nil
        end
        if session.wasAlive and deathMode==1 and not session.manual and not session.paused then
            session.deathTarget=clone.target or main.target
            if session.deathTarget then session.fightUntil=now+0.85 end
            if session.lock and not session.lock.solo then
                session.lock.solo,session.lock.owner=true,clone.ref
                if seen(session.lock.u) then session.lock.leash=math.max(session.lock.leash,clone.pos:Distance2D(pos(session.lock.u))+500) end
                if session.fixedKey=="main" then session.fixedKey="solo" end
                session.soloDown=session.mainDown
                session.deathTarget=nil
            end
        end
        solo=solo or keyboard and comboDown(m.main)
    end
    if not heroAlive and session.wasAlive then
        Combat.dropPending(main)
        main=actor(hero,m.hero)
        main.ref=hero.ref
        session.force,session.escape,session.handoff,session.yieldMain=nil,nil,nil,nil
        session.spawnRequested,session.spawnWait,session.summonedAt,session.finishEnemy=nil,nil,nil,nil
        for _,zone in ipairs(session.fields) do zone.second=nil end
    end
    session.wasAlive=heroAlive
    local comboHeld=both or solo
    local locked
    session.released=nil
    both,solo,locked=Combat.lockInput(both,solo,live,heroAlive,keyboard)
    local toggle=keyboard and m.auto:down_once()
    if toggle and session.lock then Combat.release() both,solo,locked=false,false,nil end
    session.saving=heroAlive and keyboard and m.save:down()
    if toggle or session.saving then frame.handoff,session.handoff=nil,nil end
    Combat.updatePush()
    Combat.updateHelp(live,session.saving and m.withdraw(),toggle)
    if not solo and not both and not Combat.helping(clone) then session.block=nil end
    if toggle then
        if clone.pin then Engine.push.setLane(clone,nil) end
        if live and (session.idlePush or not heroAlive and deathMode~=3 and not session.paused and not session.manual) then session.auto=true end
        clone.track,clone.refresh,clone.route=nil,nil,nil
        clone.localScan,clone.waveCheck,clone.waveFocus,clone.pathFailure=nil,nil,nil,nil
        session.auto=not session.auto
        session.manual,session.block,session.paused=nil,nil,not session.auto
        if session.auto and not live then
            local deadline=heroAlive and Combat.spawnQueue(main)
            if deadline then
                session.spawnRequested=true
                session.spawnDeadline=deadline
            else session.auto=false end
        else session.spawnRequested=nil end
    end
    if live then session.spawnRequested,session.spawnWait=nil,nil
    elseif session.spawnRequested and (not m.spawn() or now>(session.spawnDeadline or now)) then
        session.spawnRequested,session.auto=nil,false
    end
    session.explicitCombo=not not (solo or both and m.help())
    local rally=m.rally:down()
    if not rally then session.rallyBlocked=nil end
    frame.rally=live and heroAlive and keyboard and rally and not session.rallyBlocked and not toggle
        and not (comboHeld or solo or both or frame.handoff or session.lock or session.saving or Combat.helping(clone))
    if live and session.cursorAvailable and m.pin:down_once() and not session.manual and not session.saving
        and not clone.teleport and (session.auto or m.readNumber(m.idle,1,3,1)==2 and not session.paused or not heroAlive and deathMode~=3) then
        Engine.push.pin(clone)
    end
    frame.both,frame.solo,frame.locked=both,solo,locked
    frame.deathMode,frame.comboHeld,frame.toggle=deathMode,comboHeld,toggle
end
function Engine.plan(frame)
    local live,heroAlive=frame.live,frame.heroAlive
    local both,solo,locked=frame.both,frame.solo,frame.locked
    local deathMode,comboHeld,toggle=frame.deathMode,frame.comboHeld,frame.toggle
    local partner=live and not solo and m.help() and not session.block and clone or nil
    local u=both and (locked or not session.lock and choose(main,partner)) or nil
    main.searchPoint=trace(main,both,u)
    if u or not both then main.cancelSearch=nil end
    if heroAlive then
        Engine.commit(main,u and "battle" or main.searchPoint and not main.cancelSearch and "search" or "manual",u,session.released or both and not u or main.mode=="search")
    else main.target,main.mode,main.orders=nil,nil,{} end
    main.diveTarget=heroAlive and both and u or nil
    clone.diveTarget=nil
    setFocus(u)
    if u then focus.distance=main.pos:Distance2D(pos(u)) end
    if not session.block and (solo or both and m.help() or Combat.helping(clone)) then session.manual=nil end
    if not live and solo and heroAlive and not session.block and not session.yieldMain then
        local candidate=locked or not session.lock and choose(main)
        if not reflect(candidate) then session.request=candidate end
    end
    if live then
        clone.pushCount,clone.autofight,clone.incoming=nil,nil,nil
        local idle=Combat.manualReturn(clone,heroAlive,toggle)
        session.idlePush=idle==2 and not session.paused and not session.manual and not session.auto
        local push=session.auto or session.idlePush or not heroAlive and deathMode~=3 and not session.paused
        if not heroAlive and deathMode==1 then Combat.inherit(clone,toggle,solo)
        else session.fightUntil=nil end
        local active=not session.manual and not session.block
        local shared=active and not solo and both and m.help()
        local independent=shared and not u and not main.searchPoint and not session.lock and m.readNumber(m.selection,1,6,1)~=3
        local target=active and (solo or independent) and (locked or not session.lock and choose(clone)) or nil
        if not heroAlive and deathMode==1 and solo and target and not session.lock then
            session.deathTarget,session.fightUntil=target,now+0.85
        end
        local gap=shared and u and clone.pos:Distance2D(pos(u)) or 0
        if not shared or not main.trace then clone.joined=nil
        elseif u then
            clone.joined=not push or clone.ttl<=0 or clone.ttl>0.85 or gap<=clone.reach or volley(clone)==u
        end
        clone.searchPoint=trace(clone,active and (solo or independent),target)
        if clone.joined then clone.searchPoint=main.searchPoint end
        if not active or not push or solo or target or session.deathTarget or clone.joined and u then clone.pursuit=nil end
        local attacker
        if active and not frame.rally and not (comboHeld or solo or both or frame.handoff or session.lock or session.saving)
            and m.retaliate() then
            clone.canRespond=true
            attacker=Combat.counterTarget(clone,push)
        else Combat.clearResponse(clone) end
        local intent=frame.intent or {}
        frame.intent=intent
        intent.rank,intent.mode,intent.target,intent.reason=0,nil,nil,nil
        Engine.offer(intent,101,frame.rally,"rally",nil,"К герою")
        Engine.offer(intent,100,not active,"manual",nil,"Вручную")
        Engine.offer(intent,96,target,"battle",target,"Комбо")
        Engine.offer(intent,95,frame.handoff,"battle",frame.handoff,"Передача")
        Engine.offer(intent,95,shared and clone.joined and u,"battle",u,"Вместе")
        Engine.offer(intent,92,clone.searchPoint,"search",nil,"Поиск")
        local emptyMode=not heroAlive and deathMode==1 and "regroup" or m.readNumber(m.selection,1,6,1)==3 and "regroup" or "manual"
        Engine.offer(intent,90,solo,emptyMode,nil,"Нет цели")
        Engine.offer(intent,89,shared and not u and m.readNumber(m.selection,1,6,1)==3,"regroup",nil,"Нет цели")
        Engine.offer(intent,85,attacker,"battle",attacker,"Ответ")
        Engine.offer(intent,80,session.deathTarget,"battle",session.deathTarget,"После смерти")
        Engine.offer(intent,78,Engine.duo.afterRevive(frame),"battle",session.finishEnemy,"Дожать")
        Engine.offer(intent,75,not heroAlive and session.fightUntil and now<session.fightUntil,"regroup",nil,"Поиск")
        Engine.push.conversionWindow(clone,push,intent.rank==0 and not (comboHeld or solo or both or frame.rally or frame.handoff or session.lock or session.saving))
        if intent.rank==0 and push then
            local duel=Engine.push.duelTarget(clone)
            local objective=Engine.push.conversion(clone,duel)
            Engine.offer(intent,61,objective,"lane",nil,"Осада")
            Engine.offer(intent,60,duel,"battle",duel,"Автобой")
            Engine.offer(intent,50,true,"lane",nil,"Пуш")
        end
        Engine.offer(intent,40,shared and not u,"manual",nil,"Нет цели")
        if intent.rank==0 and idle==1 and heroAlive and not session.paused then
            local guardTarget
            if not both and not clone.rejoin then guardTarget=escortTarget() end
            Engine.offer(intent,30,true,"escort",guardTarget,"Рядом")
        end
        Engine.offer(intent,10,true,"manual",nil,"Вручную")
        clone.autofight=push and (intent.rank==60 or intent.rank==85)
        clone.intent=intent.reason
        Engine.commit(clone,intent.mode,intent.target)
        if intent.rank==96 and (solo or shared) or intent.rank==95 and shared and intent.target==u then
            clone.diveTarget=intent.target
        end
    end
    frame.target=u
    local soloKey=solo or frame.handoff~=nil
    local missed=comboHeld and not (both or solo or session.lock or session.releaseKeys or session.released)
    local heldCombo=both or soloKey or session.lock or missed
    local unit=both and u or nil
    if soloKey then
        if live then unit=clone.target else unit=session.request end
    elseif missed then soloKey=session.soloDown end
    if not unit and live and both and not u and not session.lock and m.help() and not session.manual and not session.block
        and clone.intent=="Комбо" then unit=clone.target end
    if session.lock then unit=locked end
    if not heldCombo or session.saving or captured() then
        session.marker=nil
    else
        local state=unit and "target" or session.lock and "fog" or missed and session.lastSelection==5 and "miss" or "search"
        local old=session.marker
        soloKey=not not (soloKey or session.lock and session.lock.solo)
        if not old or old.u~=unit or old.state~=state or old.solo~=soloKey or old.lock~=session.lock then
            session.marker={u=unit,solo=soloKey,state=state,lock=session.lock}
        end
    end
end
function Engine.offer(intent,priority,when,mode,target,reason)
    if when and priority>intent.rank then
        intent.rank,intent.mode,intent.target,intent.reason=priority,mode,target,reason
    end
end
function Engine.dispatch(frame)
    local live,heroAlive,u=frame.live,frame.heroAlive,frame.target
    if m.images() then
        if heroAlive then Engine.squad.observe(main) end
        if live then Engine.squad.observe(clone) end
    end
    if heroAlive and (main.target or main.partner or main.longChase or main.strategyName) then Combat.prepareFight(main) end
    if live and (clone.target or clone.partner or clone.longChase or clone.strategyName) then Combat.prepareFight(clone) end
    local rescueFirst=session.escape and not session.escape.free or Combat.helping(clone)
        or live and heroAlive and m.emergency() and hp(main.ref)<38 and danger(main) and not session.manual
    session.pairShot=live and heroAlive and not rescueFirst and Engine.duo.pair(u) or nil
    local first=live and heroAlive and (rescueFirst or Combat.doubleFirst(u))
    if live and heroAlive and clone.partner and not rescueFirst and not clone.longChase
        and (main.longChase or main.teleport or N.IsChannellingAbility(main.ref)) then first=true end
    if heroAlive and not first then dispatchActor(main) end
    if live then
        dispatchActor(clone)
        if u~=focus.ref then setFocus(u) end
        if u then focus.distance=main.pos:Distance2D(pos(u)) end
        if first then dispatchActor(main) end
    end
    Engine.phase="illusions"
    if m.images() or next(session.casts) or next(session.images) then
        session.issuing=true
        if m.images() then
            if heroAlive then Engine.squad.observe(main) end
            if live then Engine.squad.observe(clone) end
        end
        Engine.squad.update()
        session.issuing=false
    end
end
function Engine.traceCombo(frame)
    local dev=session.telemetry
    if not dev then return end
    if not (frame.comboHeld or frame.both or frame.solo or session.lock) then dev.nextCombo=nil return end
    if dev.nextCombo and now<dev.nextCombo then return end
    dev.nextCombo=now+0.9
    local function status(a)
        if not alive(a.ref) then return "absent" end
        local u=a.target
        if not u or not seen(u) then return (a.mode or "-").."/no target" end
        local p=a.pending
        local spell=Combat.ability(a.unit,Q)
        local q=validRef(spell) and A.CanBeExecuted(spell) or "-"
        return string.format("%s d=%.0f action=%s gate=%s flux=%s pending=%s",N.GetUnitName(u) or "?",
            a.pos:Distance2D(pos(u)),a.action or "-",tostring(a.validCombo),tostring(q),
            p and validRef(p.ref) and itemName(p.ref) or "-")
    end
    report("combo mode="..tostring(m.readNumber(m.selection,1,6,1)).." main="..status(main).." double="..status(clone))
end
function Engine.update()
    local frame=Engine.sense()
    if not frame then return end
    Engine.phase="input"
    Engine.readInput(frame)
    Engine.phase="target"
    Engine.plan(frame)
    Engine.phase="priority"
    Engine.dispatch(frame)
    Engine.phase="finish"
    session.checking,session.visibility,frameMods=false,nil,nil
    if session.telemetry then Engine.traceCombo(frame) end
end

local font,icons
local colors={
    shadow=Color(1,5,12,195),softShadow=Color(1,5,12,82),ink=Color(10,17,29,235),slot=Color(30,43,61,230),
    white=Color(245,249,255,255),dim=Color(166,187,209,255),mint=Color(90,238,199,255),
    gold=Color(255,200,112,255),red=Color(255,118,116,255),blue=Color(127,192,255,255),
    purple=Color(195,164,255,255),shade=Color(3,10,20,155),edge=Color(68,86,111,205)
}
local modes={
    rally={"СБОР","",colors.blue},
    regroup={"БОЙ","",colors.gold},search={"ПОИСК","",colors.blue},forest={"ЛЕС","",colors.mint},
    escort={"РЯДОМ","",colors.blue},battle={"КОМБО","",colors.gold},lane={"ПУШ","",colors.mint},
    manual={"РУЧНОЙ","",colors.dim}
}
local badges={["Лес"]="",["Разведка"]="",["Телепорт"]="",["Обход"]="",
    ["Добивание"]="",["Подход"]="",["Осада"]="",["Рядом"]=""}
local art={["Сбить ТП"]="item_sheepstick",["Разведка Спарком"]=F,["К герою"]=D,["ТП к герою"]="item_tpscroll",["Атака"]=D,["Пуш"]=D,["Волна"]=D,["ТП к цели"]="item_tpscroll",["К выходу"]=F,["Сбить каст"]="item_sheepstick",["Залп"]=D,["Щит крипу"]="item_mjollnir",["Блинк"]="item_blink",["Сбить Linken’s"]=Q,["BKB"]="item_black_king_bar",["Hex"]="item_sheepstick",["Abyssal"]="item_abyssal_blade",["Atos"]="item_rod_of_atos",
    ["Manta"]="item_manta",["Очищение"]="item_manta",["Satanic"]="item_satanic",["Orchid"]="item_orchid",["Blade Mail"]="item_blade_mail",["Поле"]=W,["Спарк"]=F,["Поток"]=Q,["Пика"]=PIKE,["Рывок"]=PIKE,["Серия"]=PIKE,["Мидас"]="item_hand_of_midas",
    ["Дагон"]="item_dagon_5",["Bloodthorn"]=THORN,["Телепорт"]="item_travel_boots"}
local spellRow={Q,W,F,D}
do
    local textures={["Добивание"]="item_quelling_blade",["Подход"]="item_phase_boots",["Осада"]="item_desolator",["Рядом"]=W}
    function Engine.hud.actionIcon(action,mode,x,y,k,r,color)
        local tile=textures[action]
        local asset=action=="Щит" and clone.giftIcon or action=="Сбить Linken’s" and clone.pending and validRef(clone.pending.ref) and itemName(clone.pending.ref) or art[action]
        if tile and (m.readNumber(m.statusArt,1,2,1)==1 or not icons) then asset=tile end
        local side=18*k
        if asset and Engine.hud.paintIcon(texture(asset),x,y,side,side,colors.white,r*k) then return end
        local glyph=badges[action] or mode[2]
        if icons and glyph then
            local size=math.max(1,math.floor(13*k+0.5))
            local p=Vec2(math.floor(x+9*k+0.5),math.floor(y+9*k+0.5))
            Engine.hud.drawText(icons,size,p,glyph,color,{true,true})
        elseif not Engine.hud.paintIcon(texture(tile or D),x,y,side,side,colors.white,r*k) then
            Engine.hud.drawText(font,math.max(1,math.floor(12*k)),Vec2(x+9*k,y+9*k),action:match("^[%z\1-\127\194-\244][\128-\191]*") or "·",color,{true,true})
        end
    end
end
local waiting={"ДВОЙНИК","",colors.blue}
function Engine.hud.summonStatus()
    local ult=hero.ability_by_name and hero.ability_by_name[D]
    if not validRef(ult) or A.GetLevel and A.GetLevel(ult)==0 then return "Не изучен","–",0,colors.dim end
    local cd=A.GetCooldown(ult) or 0
    if alive(hero.ref) and session.spawnWait and (now or Data.curtime)<session.spawnWait.untilTime then return "Призыв","…",1,colors.blue end
    if cd>0 then
        local full=A.GetCooldownLength and A.GetCooldownLength(ult) or 0
        return "Перезарядка",math.ceil(cd).."с",full>0 and math.max(0,1-cd/full) or 0,colors.gold
    end
    if not alive(hero.ref) then return "Герой погиб","–",0,colors.dim end
    if session.spawnRequested then return "Призыв","…",1,colors.blue end
    if (hero.mana or 0)<(A.GetManaCost(ult) or 0) then return "Нет маны","–",1,colors.blue end
    if A.CanBeExecuted(ult)~=-1 then return "Недоступен","–",0,colors.dim end
    return "Готов","OK",1,colors.mint
end
Engine.hud.size={w=260,h=100,battle=134,header=46,other=46,gap=5}
Engine.hud.palette={{70,167,245},{158,71,255},{255,42,61},{14,211,183},{255,86,164},{111,125,148}}
Engine.hud.short={[texture(Q)]="Q",[texture(W)]="W",[texture(F)]="E",[texture(D)]="ДВ",
    [texture("item_sheepstick")]="HX",[texture(THORN)]="BT",[texture(PIKE)]="PK",
    [texture("item_manta")]="MA",[texture("item_blink")]="BL",[texture("item_black_king_bar")]="BK"}
function Engine.hud.sprite(name,x,y,w,h,tint,r)
    if not name or not Render or not Render.LoadImage or not Render.Image then return false end
    local store=panel.atlas
    if not store or store.load~=Render.LoadImage or store.draw~=Render.Image or store.scene~=session then
        store={load=Render.LoadImage,draw=Render.Image,scene=session,entries={},count=0}
        panel.atlas=store
    end
    local sprite=store.entries[name]
    if sprite and sprite.retry then
        if now<sprite.retry then return false end
        sprite=nil
    end
    if not sprite then
        if store.count>=128 then store.entries={} store.count=0 end
        local handle=store.load(name)
        if type(handle)=="number" and handle>0 then
            sprite={handle=handle,aspect=name:find("/items/",1,true) and 88/64 or 1}
        else sprite={retry=now+3} end
        if not store.entries[name] then store.count=store.count+1 end
        store.entries[name]=sprite
        if sprite.retry then return false end
    end
    if sprite.w~=w or sprite.h~=h then
        local ratio=(w/h)/sprite.aspect
        local u,v=0.5*math.max(0,1-ratio),0.5*math.max(0,1-1/ratio)
        sprite.lo,sprite.hi=Vec2(u,v),Vec2(1-u,1-v)
        sprite.w,sprite.h=w,h
    end
    local result=store.draw(sprite.handle,Vec2(x,y),Vec2(w,h),tint,r,0,sprite.lo,sprite.hi,0)
    if result~=false then return true end
    sprite.retry=now+3
    return false
end
function Engine.hud.paintIcon(name,x,y,w,h,tint,r)
    x,y=math.floor(x+0.5),math.floor(y+0.5)
    w,h=math.max(1,math.floor(w+0.5)),math.max(1,math.floor(h+0.5))
    r=math.max(0,math.min(w*0.5,h*0.5,r or 0))
    if Engine.hud.sprite(name,x,y,w,h,tint,r) then return true end
    if panel.imageFn~=R.image then panel.imageFn,panel.missing=R.image,nil end
    local failed=panel.missing
    if name and R.image and (not failed or not failed[name] or failed[name]<=now) then
        local result=R.image(name,Vec2(x,y),Vec2(w,h),false,tint,r)
        if result~=false then
            if failed then failed[name]=nil end
            return true
        end
        panel.missing=failed or {}
        panel.missing[name]=now+1
    end
    return false
end
function Engine.hud.zoneIcon(id,x,y,w,r)
    if not Engine.hud.paintIcon(texture(id),x,y,w,w,colors.white,r) then
        Engine.hud.drawText(font,w*0.72,Vec2(x+w/2,y+w/2),Engine.hud.short[texture(id)] or "·",colors.white,{true,true})
    end
end
do
    local H=Engine.hud
    local families={{"MuseoSansEx","Arial"},{"Arial Bold","Segoe UI Bold","Arial Black"},{"Arial","Tahoma"}}
    local exact=families

    local handles={lib={},native={}}
    local functions={}
    local nativeRejected=false
    local samples={"iiiiWWWW","Двойник 22с","0123456789","Готов OK"}
    local function metric(fn,id,px,str)
        if not fn then return end
        local d=fn(id,px,str)
        if d and tonumber(d.x) and tonumber(d.y) and d.x>=0 and d.y>0 and d.x<100000 and d.y<10000 then return d end
    end
    local function loadFace(name,native)
        local bucket=native and handles.native or handles.lib
        if bucket[name]~=nil then return bucket[name] or nil end
        local create=native and functions[4] or functions[1]
        local measure=native and functions[5] or functions[2]
        local draw=native and functions[6] or functions[3]
        if not create or not draw or native and not measure then return end
        local id
        if native then
            local flag=Enum.FontCreate and Enum.FontCreate.FONTFLAG_ANTIALIAS or 0
            id=create(name,flag,(name=="Arial Bold" or name=="Segoe UI Bold") and 700 or 400)
            if not id then id=create(name) end
        else id=create(name,{"FONTFLAG_ANTIALIAS"}) end
        if not id or type(id)=="number" and id<0 then bucket[name]=false return end
        local sign={}
        if name~="FontAwesomeEx" and measure then
            for i,str in ipairs(samples) do
                local d=metric(measure,id,24,str)
                if not d or d.x<1 then bucket[name]=false return end
                sign[i]=string.format("%.3f/%.3f",d.x,d.y)
            end
        end
        local face={name=name,id=id,native=native,measure=measure,draw=draw,signature=table.concat(sign,"|")}
        bucket[name]=face
        return face
    end
    local function distinct(a,b)
        return a and (not b or a.id~=b.id and (not a.measure or not b.measure or a.signature~=b.signature))
    end
    local function choose(index)

        local names=families[index] or families[1]
        local native=not nativeRejected and functions[4] and functions[5] and functions[6]
        local nativeDefault=native and (loadFace("MuseoSansEx",true) or loadFace("Arial",true))
        local libDefault=loadFace("MuseoSansEx",false)
        if index==1 then return libDefault or nativeDefault or loadFace("Arial",not not native) end
        -- Try installed fonts first on the native renderer; wrapper fallback uses its own handles.
        for _,name in ipairs(names) do
            local f=native and loadFace(name,true)
            if distinct(f,nativeDefault) then return f end
            f=loadFace(name,false)
            if distinct(f,libDefault) then return f end
        end
        return libDefault or nativeDefault or loadFace("Arial",not not native)
    end
    function H.textSize(f,px,str)
        if not f then return end
        return metric(f.measure,f.id,px,str)
    end
    function H.drawText(f,px,at,str,color,align)
        if not f then return end
        if not f.native then
            if f==font and panel.syntheticBold then
                f.draw(f.id,px,Vec2(at.x+1,at.y),str,color,align)
            end
            return f.draw(f.id,px,at,str,color,align)
        end
        local d=H.textSize(f,px,str)
        if not d then return end
        local x=at.x-(align and align[1] and d.x*0.5 or 0)
        local y=at.y-(align and align[2] and d.y*0.5 or 0)
        if f==font and panel.syntheticBold then
            f.draw(f.id,px,str,Vec2(math.floor(x+0.5)+1,math.floor(y+0.5)),color)
        end
        local res=f.draw(f.id,px,str,Vec2(math.floor(x+0.5),math.floor(y+0.5)),color)
        if res==false then
            nativeRejected=true
            panel.family=nil
        end
    end
    function H.selectFont()
        local index=m.readNumber(m.fontFace,1,3,1)
        if not families[index] then index=1 end
        local new={R.font,R.text_size,R.text,Render and Render.LoadFont,Render and Render.TextSize,Render and Render.Text}
        for i=1,6 do
            if functions[i]~=new[i] then
                functions,handles,nativeRejected=new,{lib={},native={}},false
                panel.family=nil
                break
            end
        end
        if panel.family==index and font then return true end
        local chosen=choose(index)
        font=chosen
        icons=loadFace("FontAwesomeEx",false) or not nativeRejected and loadFace("FontAwesomeEx",true)
        panel.family=index
        panel.faceFallback=true
        panel.faceName=chosen and chosen.name or "недоступен"
        for _,name in ipairs(exact[index] or exact[1]) do
            if chosen and chosen.name==name then panel.faceFallback=false break end
        end
        panel.syntheticBold=index==2 and panel.faceFallback
        -- Widths depend on the selected face.
        panel.widths,panel.widthCount=nil,0
        panel.shades=nil
        if not font then
            handles.lib["MuseoSansEx"],handles.native["MuseoSansEx"]=nil,nil
            return false
        end
        if panel.faceReported~=index.."/"..chosen.name then
            panel.faceReported=index.."/"..chosen.name
            if m.debug() then report("HUD font "..(families[index] or families[1])[1].." -> "..chosen.name..(chosen.native and " (Render)" or " (lib)")) end
        end
        return true
    end
    local presets={{},{250,251,255},{134,255,216},{208,180,255},{255,199,151},{146,220,255}}
    local function tint(key,r,g,b)
        if key=="foreInk" then r,g,b=Engine.hud.readableRGB(r,g,b) end
        local id=r*65536+g*256+b
        local entry=panel[key]
        if not entry or entry.id~=id then
            entry={id=id,color=Color(r,g,b,255)}
            panel[key]=entry
            panel.shades=nil
        end
        return entry.color
    end
    function H.readableRGB(r,g,b)
        local luminance=0.2126*r+0.7152*g+0.0722*b
        if luminance>=145 then return r,g,b end
        local mix=(145-luminance)/math.max(1,255-luminance)
        return math.floor(r+(255-r)*mix+0.5),math.floor(g+(255-g)*mix+0.5),math.floor(b+(255-b)*mix+0.5)
    end
    function H.letterStyle()
        local idx=m.readNumber(m.foreground,1,7,1)
        panel.inkScope=m.readNumber(m.inkScope,1,3,1)
        panel.textShade=m.readNumber(m.textShade,1,3,1)
        panel.typeColor=nil
        if idx==7 then panel.typeColor=tint("foreInk",m.textInk())
        elseif idx>1 and presets[idx] then
            local c=presets[idx]
            panel.typeColor=tint("foreInk",c[1],c[2],c[3])
        end

    end
    function H.animateInk(col,timer,phase,amount)
        if not panel.textPhase or col==colors.ink or col==colors.red or col==colors.gold then return col end
        if timer and panel.textScope==1 or not timer and panel.textScope==2 then return col end
        local u=(panel.textPhase+(phase or 0))%1
        local f=amount or (0.5-0.5*math.cos(u*6.2831853))
        if not amount and panel.textFX==4 then f=f^5 end
        local level=math.floor(f*panel.textPower*48+0.5)
        if level==0 then return col end
        local ramp=panel.textInks[col]
        if not ramp then
            if (panel.textRows or 0)>=64 then panel.textInks,panel.textRows={},0 end
            panel.textRows=(panel.textRows or 0)+1
            ramp={} panel.textInks[col]=ramp
        end
        if not ramp[level] then
            local r,g,b=col.r or col[1],col.g or col[2],col.b or col[3]
            if not r or not g or not b then return col end
            local a=level/48
            local close=math.abs(r-panel.textR)+math.abs(g-panel.textG)+math.abs(b-panel.textB)<105
            local function ch(v,h,accent)
                if close then h=accent end
                if panel.textFX==2 then h=v*0.16+h*0.84 end
                return math.floor(v+(h-v)*a+0.5)
            end
            local rr,gg,bb=H.readableRGB(ch(r,panel.textR,255),ch(g,panel.textG,128),ch(b,panel.textB,218))
            ramp[level]=Color(rr,gg,bb,col.a or col[4] or 255)
        end
        return ramp[level]
    end
    function H.drawLetterShadow(face,px,x,y,str,shadow)
        if not shadow then return end
        if px>=17 then H.drawText(face,px,Vec2(x+1,y+shadow+1),str,colors.softShadow,{true,true}) end
        H.drawText(face,px,Vec2(x,y+shadow),str,colors.shadow,{true,true})
    end
    local sweepWeights={0.19,0.56,0.92,0.56,0.19}
    function H.letterSweep(str,x,y,px,base,timer,phase,shadow)
        if not font or not font.native or panel.syntheticBold or not Render or not Render.PushClip or not Render.PopClip
            or panel.textPasses<#sweepWeights then return false end
        local size=H.textSize(font,px,str)
        if not size or size.x<14 or size.y<=0 then return false end
        local left=math.floor(x-size.x*0.5+0.5)
        local top=math.floor(y-size.y*0.5+0.5)
        local span=math.max(9,math.min(size.x*(panel.textFX==4 and 0.39 or 0.62),66))
        local progress=(panel.textPhase+(phase or 0))%1
        local origin=left+progress*(size.x+span)-span
        local at=Vec2(left,top)
        H.drawLetterShadow(font,px,x,y,str,shadow)
        H.drawText(font,px,Vec2(x,y),str,base,{true,true})
        for i,weight in ipairs(sweepWeights) do
            local l=math.max(left-1,math.floor(origin+span*(i-1)/#sweepWeights+0.5))
            local r=math.min(left+size.x+1,math.floor(origin+span*i/#sweepWeights+0.5))
            if r>l and H.native("PushClip",Vec2(l,top-3),Vec2(r,top+size.y+3),true) then
                local ink=H.animateInk(base,timer,phase,weight)
                local ok,result=pcall(font.draw,font.id,px,str,at,ink)
                Render.PopClip()
                panel.textPasses=panel.textPasses-1
                if not ok or result==false then
                    nativeRejected=true
                    panel.family=nil
                    break
                end
            end
        end
        return true
    end
    function H.letters(str,x,y,px,base,timer,phase,shadow)
        if not panel.textPhase or panel.textFX<3 or base==colors.ink or base==colors.red or base==colors.gold
            or timer and panel.textScope==1 or not timer and panel.textScope==2 or #str>80 or px<12 then return false end
        if H.letterSweep(str,x,y,px,base,timer,phase,shadow) then return true end
        if px<=16 or panel.textPasses<2 then return false end
        if panel.glyphFont~=font or (panel.glyphCount or 0)>=96 then
            panel.glyphs,panel.glyphCount,panel.glyphFont={},0,font
        end
        local key=px.."|"..str
        local row=panel.glyphs[key]
        if not row then
            local size=H.textSize(font,px,str)
            if not size or size.x<=0 then return false end
            local prefix,previous="",0
            row={}
            for ch in str:gmatch("[\1-\127\194-\244][\128-\191]*") do
                prefix=prefix..ch
                local d=H.textSize(font,px,prefix)
                if not d or d.x<previous then return false end
                local single=H.textSize(font,px,ch)
                if ch~=" " and (not single or math.abs((d.x-previous)-single.x)>math.max(1.8,single.x*0.24)) then return false end
                row[#row+1]={ch,(previous+d.x-size.x)*0.5}
                previous=d.x
            end
            if #row<2 or prefix~=str then return false end
            panel.glyphCount=panel.glyphCount+1
            panel.glyphs[key]=row
        end
        if panel.textPasses<#row then return false end
        panel.textPasses=panel.textPasses-#row
        H.drawLetterShadow(font,px,x,y,str,shadow)
        for i,v in ipairs(row) do
            if v[1]~=" " then
                local ink=H.animateInk(base,timer,(phase or 0)-(i-1)/math.max(5,#row))
                H.drawText(font,px,Vec2(x+v[2],y),v[1],ink,{true,true})
            end
        end
        return true
    end
    function H.letterTint(base,timer)
        if not panel.typeColor or base==colors.ink or base==colors.red or base==colors.gold then return base end
        local scope=panel.inkScope
        if (scope==2 and timer) or (scope==3 and not timer) then return base end
        return panel.typeColor
    end
    function H.textShadow(auto,k)
        if panel.textShade==3 or panel.textShade~=2 and not auto then return nil end
        return math.max(1,math.floor(k or 1))
    end
end
function Engine.hud.panelTheme()
    local value,glass,choice=m.readNumber(m.transparency,0,100,26),m.glass(),m.readNumber(m.palette,1,8,8)
    local shine=glass and m.readNumber(m.sheen,0,100,67) or 0
    local color=Engine.hud.palette[choice]
    local r,g,b
    if choice==8 and m.readNumber(m.skin,1,11,1)==11 then r,g,b=143,126,255
    elseif choice==7 then r,g,b=m.hudInk()
    else color=color or Engine.hud.palette[1] r,g,b=color[1],color[2],color[3] end
    if panel.themeSkin~=m.readNumber(m.skin,1,11,1) or panel.alpha~=value or panel.glass~=glass or panel.sheen~=shine or panel.r~=r or panel.g~=g or panel.b~=b or panel.paletteChoice~=choice then
        panel.paletteChoice,panel.themeSkin=choice,m.readNumber(m.skin,1,11,1)
        panel.alpha,panel.glass,panel.sheen,panel.r,panel.g,panel.b=value,glass,shine,r,g,b
        local opacity=1-value/100
        local function byte(x) return math.max(0,math.min(255,math.floor(x+0.5))) end
        local function tint(x,y,z,a) return Color(x,y,z,byte(a*opacity)) end
        local function hue(depth,white,alpha)
            return tint(byte(r*depth+white),byte(g*depth+white),byte(b*depth+white+3),alpha)
        end
        local function gloss(depth,white,alpha) return hue(depth,white,alpha*shine/100) end
        local function ink(depth,white)
            return Color(byte(r*depth+white),byte(g*depth+white),byte(b*depth+white),255)
        end
        local base=math.min(0.36,72/math.max(1,0.22*r+0.69*g+0.09*b))
        panel.theme={
            plate=hue(choice==8 and (m.readNumber(m.skin,1,11,1)==11 and 0.065 or 0.078) or base,7,255),fog=hue(choice==8 and (m.readNumber(m.skin,1,11,1)==11 and 0.10 or 0.11) or base,9,255),
            lineTop=choice==8 and tint(163,145,208,glass and 63+shine*0.30 or 45) or hue(0.82,30,glass and 140+shine*0.65 or 110),
            lineBottom=hue(0.55,24,glass and 34+shine*0.14 or 28),
            contour=hue(0.68,54,170),
            violet=ink(0.78,54),island=tint(182,185,235,38),bed=tint(5,6,16,128),
            pebble=hue(0.33,26,192),frostText=ink(0.16,189),
            slot=hue(0.06,3,193),chip=hue(0.35,151,72),tray=hue(0.05,3,178),
            rim=hue(0.28,172,glass and 101 or 42),
            sky=gloss(0.12,176,32),lit=gloss(0.36,140,96),
            fade=tint(18,19,32,0),shine=gloss(0.21,165,63),
            urgent=tint(111,13,39,217),
            glassText=ink(0.13,220),ice=ink(0.37,164),accent=ink(0.54,113),
            reflection=gloss(0.32,115,23),well=hue(0.10,1,171),edge=gloss(0.23,187,144)
        }
    end
    local amount=m.shadowOn() and m.readNumber(m.shadowDepth,0,100,65) or 0
    local strength=math.sqrt(1-value*0.01)*amount*0.01
    local shadowMode=m.readNumber(m.shadowStyle,1,3,1)
    local spread=m.readNumber(m.shadowSpread,50,180,100)
    panel.shadowQuality=m.readNumber(m.shadowQuality,1,2,2)==2
    if amount==0 and panel.unsupported then panel.unsupported.Shadow=nil end
    local shadowSkin=choice==8 and m.readNumber(m.skin,1,11,1) or 0
    if panel.shadowSkin~=shadowSkin or panel.shadowStrength~=strength or panel.shadowAmount~=amount or panel.shadowMode~=shadowMode or panel.shadowSpread~=spread or panel.shadowTheme~=panel.theme then
        panel.shadowMode,panel.shadowSpread,panel.shadowTheme,panel.shadowSkin=shadowMode,spread,panel.theme,shadowSkin
        panel.shadowAmount,panel.shadowStrength=amount,strength
        local sr,sg,sb=r,g,b
        if choice==8 then
            local hints={0x46baff,0xff496a,0xa8d62d,0x67ffcb,0xffd77b,0xff6558,0xff494c,0xffb52c,0xeacd87,0xffdf55,0x8f7eff}
            local v=hints[m.readNumber(m.skin,1,11,1)] or hints[11]
            sr,sg,sb=math.floor(v/65536),math.floor(v/256)%256,v%256
        end
        local function tint(x,y,z,a) return Color(math.floor(x),math.floor(y),math.floor(z),math.min(255,math.floor(a*strength*1.25+0.5))) end
        -- Independent implementation of the ambient + contact layers described by
        -- Smooth (fursonek/smooth, docs/DESIGN.md, Glass). Native Windows brushes
        -- cannot run in this renderer; keep a single rounded silhouette instead.
        if shadowMode==3 then
            panel.ambient=tint(sr*0.73+20,sg*0.73+20,sb*0.73+20,124)
        elseif shadowMode==2 then panel.ambient=tint(1,2,5,142)
        else panel.ambient=tint(10+sr*0.12,12+sg*0.12,17+sb*0.12,112) end
        panel.contact=tint(1,2,5,154)
        panel.penumbra=tint(1,3,7,90)
        if shadowMode==3 then
            panel.shadowFallback={tint(sr,sg,sb,10),tint(sr,sg,sb,17),tint(sr,sg,sb,23),tint(1,2,5,40)}
        else
            local factor=shadowMode==2 and 1.5 or 1
            panel.shadowFallback={tint(2,4,9,9*factor),tint(2,4,9,15*factor),tint(2,4,9,23*factor),tint(1,2,5,40*factor)}
        end
        panel.spread=(1+amount*0.006)*spread/100
    end
    panel.blur=m.blurOn() and m.readNumber(m.blur,0,100,56)/100 or 0
    if panel.blur==0 or panel.blurFn~=(Render and Render.Blur) then panel.blurRetry=nil end
    panel.deepBlur=m.readNumber(m.blurQuality,1,2,1)==2
    panel.blurLeft=panel.deepBlur and 10 or 7
    panel.blurTagLeft=panel.deepBlur and 8 or 5
    panel.blurAreas=panel.blurAreas or {}
    panel.blurUsed=0
    panel.shadowLeft=16
    panel.shadowTagLeft=12
    panel.shadowAreas=panel.shadowAreas or {}
    panel.shadowUsed=0
    panel.tagBlur=panel.blur>0 and m.blurTags()
    panel.tagBudget=panel.tagBlur and (panel.deepBlur and 5 or 4) or 0
    panel.motion=m.readNumber(m.lightSpeed,0,200,100)*0.01
    panel.beam=m.readNumber(m.beam,1,5,1)
    panel.glint=m.anim() and panel.motion>0
    panel.barMotion=panel.glint and m.barMotion() and m.readNumber(m.barPower,0,100,73)>0 and m.readNumber(m.barSpeed,0,200,100)>0
    panel.barMode=m.readNumber(m.barMode,1,5,1)
    panel.barSpeed=m.readNumber(m.barSpeed,0,200,100)/100*panel.motion
    panel.barPower=m.readNumber(m.barPower,0,100,73)/100
    panel.barSize=m.readNumber(m.barSize,30,180,100)/100
    panel.barBudget=110
    if panel.barTheme~=panel.theme or panel.barIntensity~=panel.barPower then
        panel.barTheme,panel.barIntensity,panel.barInks=panel.theme,panel.barPower,{}
        panel.barInkCount=0
    end
    panel.sweep=panel.glint and m.glint()
    panel.edgeMotion=panel.glint and m.edgeMotion() and m.readNumber(m.edgeRate,0,200,100)>0 and m.readNumber(m.edgePower,0,100,65)>0
    panel.edgeRate=m.readNumber(m.edgeRate,0,200,100)*0.01*panel.motion
    panel.edgePower=m.readNumber(m.edgePower,0,100,65)*0.01
    panel.outlines={}
    panel.edgeInks=panel.edgeInks or {}
    if panel.edgeTheme~=panel.theme or panel.edgeIntensity~=panel.edgePower or panel.edgeAlpha~=panel.alpha then
        panel.edgeTheme,panel.edgeIntensity,panel.edgeAlpha,panel.edgeInks=panel.theme,panel.edgePower,panel.alpha,{}
    end
    panel.shine=glass and shine>0 and value<100 and panel.gradient~=nil and not panel.flat
    panel.reflex=panel.glint and panel.shine and m.reflex()
    panel.signals=panel.glint and m.signals()

    Engine.hud.letterStyle()
    panel.textPasses=44
    panel.textPhase=nil
    if panel.glint and m.readNumber(m.textFX,1,4,2)>1 and m.readNumber(m.textPower,0,100,78)>0 then
        local r,g,b=m.textAccent()
        local key=(r*256+g)*256+b+m.readNumber(m.textFX,1,4,2)*16777216
        if panel.textKey~=key or panel.textTheme~=panel.theme or panel.textBase~=panel.typeColor then
            panel.textInks,panel.textKey,panel.textTheme,panel.textBase,panel.textRows={},key,panel.theme,panel.typeColor,0
        end
        panel.textR,panel.textG,panel.textB=r,g,b
        panel.textFX,panel.textScope,panel.textPower=m.readNumber(m.textFX,1,4,2),m.readNumber(m.textScope,1,3,1),math.sqrt(m.readNumber(m.textPower,0,100,78)*0.01)
        panel.textPhase=Data.curtime*m.readNumber(m.textRate,10,220,75)*0.006*panel.motion
    end
    return panel.theme
end
function Engine.hud.wash(x,y,w,h,r,c1,c2,c3,c4,base)
    if w<=0 or h<=0 then return end
    local p,q=Vec2(x,y),Vec2(x+w,y+h)
    r=math.max(0,math.min(r,h*0.5,w*0.5))
    if panel.gradient and not panel.flat then
        local result=panel.gradient(p,q,c1,c2,c3,c4,r,0)
        if result==false and R.gradient and panel.gradient~=R.gradient then
            panel.gradient=R.gradient
            result=panel.gradient(p,q,c1,c2,c3,c4,r,0)
        end
        if result~=false then return end
        panel.flat=true
    end
    R.filled_rect(p,q,base or c1,r)
end
-- Smooth-inspired glass. The blur, background and rim share one clipped shape.
function Engine.hud.lens(x,y,w,h,r,k,large,edge)
    if panel.alpha>=100 or w<=0 or h<=0 then return end
    local t=panel.theme
    local l,top,u,v,rad=Engine.hud.pixelBox(x,y,w,h,r)
    if not l then return end
    local p,q=Vec2(l,top),Vec2(u,v)
    if panel.shine then
        Engine.hud.wash(l,top,u-l,v-top,rad,t.fog,t.plate,t.plate,t.fog,t.plate)
        if large then
            local inset=math.max(1.5,1.8*k)
            Engine.hud.wash(l+inset,top+inset,u-l-inset*2,v-top-inset*2,math.max(0,rad-inset),
                t.shine,t.fade,t.fade,t.lineBottom,t.fade)
            Engine.hud.outline(l+inset,top+inset,u-inset,v-inset,math.max(0,rad-inset),t.lineBottom,math.max(1,0.65*k),true)
        end
    else R.filled_rect(p,q,t.plate,rad) end
    local stroke=math.max(1,k*0.90)
    local half=stroke*0.5
    Engine.hud.outline(l,top,u,v,rad,edge or t.contour,stroke)
    if large and panel.shine and panel.sweep then
        local len=u-l-2*rad
        local size=math.min(len*0.28,51*k)
        if size<1 then return end
        local cx=l+rad+size+(len-2*size)*(panel.light or 0.5)
        Combat.gradient(cx-size,top+half,size,stroke,t.fade,t.reflection,0)
        Combat.gradient(cx,top+half,size,stroke,t.reflection,t.fade,0)
    end
end
function Engine.hud.light(x,y,k)
    if not panel.shine or not panel.sweep then panel.light,panel.lightAt=0.28,nil return end
    local goal=0.5+0.36*math.sin(now*0.82)
    local mx,my=panel.mx,panel.my
    if mx and my and mx>=x-40*k and mx<x+300*k and my>y-40*k and my<y+170*k then
        goal=math.min(1,math.max(0,(mx-x)/(260*k)))
    end
    local dt=math.max(0,math.min(0.2,now-(panel.lightAt or now)))
    panel.light=(panel.light or goal)+(goal-(panel.light or goal))*(1-math.exp(-11*dt))
    panel.lightAt=now
end
local laneNames={"Верхняя","Центр","Нижняя"}
local structureNames={C_DOTA_BaseNPC_Tower="Башня",C_DOTA_BaseNPC_Barracks="Казарма",C_DOTA_BaseNPC_Fort="Трон"}
function Engine.hud.storePanel()
    if db then db.arc_warden_drag={x=panel.x,y=panel.y,sx=panel.sx,sy=panel.sy} end
    if type(m.dragX.set)=="function" and type(m.dragY.set)=="function" then
        m.dragX:set(math.floor(100000*panel.x+0.5))
        m.dragY:set(math.floor(100000*panel.y+0.5))
    end
end
function Engine.hud.savePanel()
    if panel.active and panel.changed then Engine.hud.storePanel() end
    panel.active,panel.changed=false,false
end
function Engine.hud.panelVisible(live)
    if live==nil then live=clone.mode~=nil and alive(clone.ref) end
    return session.enabled and m.on() and R and m.bar() and (live or m.preview() and validRef(hero.ref))
end
function Engine.hud.panelBounds(screen,k)
    local sx,sy=m.readNumber(m.x,10,90,74),m.readNumber(m.y,6,92,80)
    local adjusted=panel.sx and (panel.sx~=sx or panel.sy~=sy)
    if not panel.x then
        local saved=db and db.arc_warden_drag
        if type(saved)=="table" and type(saved.x)=="number" and type(saved.y)=="number"
            and saved.x>=0 and saved.x<=1 and saved.y>=0 and saved.y<=1 then
            panel.x,panel.y=saved.x,saved.y
            if type(saved.sx)=="number" and type(saved.sy)=="number" then
                panel.sx,panel.sy=saved.sx,saved.sy
                adjusted=saved.sx~=sx or saved.sy~=sy
            end
        else
            local x,y=m.dragX(),m.dragY()
            if type(x)=="number" and type(y)=="number" and x>=0 and y>=0 and x<=100000 and y<=100000 then
                panel.x,panel.y=x/100000,y/100000
            end
        end
    end
    local sz=Engine.hud.size
    local maxX,maxY=math.max(2,screen.x-(sz.w+4)*k-2),math.max(2,screen.y-(sz.battle+5)*k-2)
    if not panel.x or panel.sx and panel.sx~=sx then
        panel.x=math.max(0,math.min(1,(screen.x*sx/100-sz.w*k*0.5-2)/math.max(1,maxX-2)))
    end
    if not panel.y or panel.sy and panel.sy~=sy then
        panel.y=math.max(0,math.min(1,(screen.y*sy/100-2)/math.max(1,maxY-2)))
    end
    panel.sx,panel.sy=sx,sy
    if adjusted and not panel.active then Engine.hud.storePanel() end
    panel.dx,panel.dy=maxX-2,maxY-2
    panel.w,panel.h=sz.w*k,sz.header*k
    return 2+panel.x*panel.dx,2+panel.y*panel.dy
end
function Engine.hud.overHeader(mx,my)
    if not panel.w or not mx or not my then return false end
    local x,y=2+panel.x*panel.dx,2+panel.y*panel.dy
    return mx>=x and mx<=x+panel.w and my>=y and my<=y+panel.h
end
function Engine.hud.grabPanel(mx,my)
    if panel.active or captured() or not Engine.hud.overHeader(mx,my) then return false end
    panel.ox,panel.oy=mx-2-panel.x*panel.dx,my-2-panel.y*panel.dy
    panel.active,panel.changed=true,false
    return true
end
function Engine.hud.movePanel(mx,my)
    if not panel.active or not mx or not my then return end
    local x=math.max(0,math.min(1,(mx-panel.ox-2)/math.max(1,panel.dx)))
    local y=math.max(0,math.min(1,(my-panel.oy-2)/math.max(1,panel.dy)))
    if panel.x~=x or panel.y~=y then panel.changed=true end
    panel.x,panel.y=x,y
end
function Engine.hud.panelKey(e)
    if not e or not Input.GetCursorPos or not Enum.ButtonCode or not Enum.EKeyEvent or e.key~=Enum.ButtonCode.KEY_MOUSE1 then return true end
    if e.event==Enum.EKeyEvent.EKeyEvent_KEY_UP then
        panel.down=false
        if panel.captured or panel.active then
            if panel.active then Engine.hud.movePanel(Input.GetCursorPos()) end
            Engine.hud.savePanel()
            panel.captured=false
            return false
        end
    elseif e.event==Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
        if panel.captured and panel.down then return false end
        panel.captured=false
        panel.down=true
        if Engine.hud.panelVisible() and Engine.hud.grabPanel(Input.GetCursorPos()) then
            panel.captured=true
            return false
        end
    end
    return true
end
function Engine.hud.panelPosition(screen,k)
    local x,y=Engine.hud.panelBounds(screen,k)
    panel.mx,panel.my=nil,nil
    if not Input.GetCursorPos then return x,y end
    local mx,my=Input.GetCursorPos()
    panel.mx,panel.my=mx,my
    if panel.active and captured() then
        Engine.hud.savePanel()
    end
    if not (Input.IsKeyDown and Enum.ButtonCode and Enum.ButtonCode.KEY_MOUSE1) then
        if panel.active then Engine.hud.movePanel(mx,my) end
        return 2+panel.x*panel.dx,2+panel.y*panel.dy,Engine.hud.overHeader(mx,my)
    end
    local down=Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1,true)
    if down and not panel.down and not panel.pinHeld then Engine.hud.grabPanel(mx,my) end
    panel.down=down
    if not down and not panel.active then panel.captured=false end
    if panel.active then
        Engine.hud.movePanel(mx,my)
        if not down then Engine.hud.savePanel() end
    end
    return 2+panel.x*panel.dx,2+panel.y*panel.dy,Engine.hud.overHeader(mx,my)
end
Combat.ramps={}
function Combat.tone(r,g,b,a,r2,g2,b2)
    local channels={}
    local nativeColor=Color
    local function Color(x,y,z,alpha)
        local c=nativeColor(x,y,z,alpha)
        channels[c]={x,y,z,alpha}
        return c
    end
    local tint=Color(r,g,b,a)
    local ramp={smooth={},air={},sparkShine={},under=Color(1,8,18,114),halo={},bloom={},core={},hair={},silk={},pulse={},aurora={},dim=Color(r,g,b,105),rim=Color(r,g,b,52)}
    for i=0,32 do
        local f=i/32
        local x,y,z=math.floor(r+(r2-r)*f),math.floor(g+(g2-g)*f),math.floor(b+(b2-b)*f)
        local glow=4*f*(1-f)
        local function fade(c) return math.floor(c+(255-c)*0.46*glow) end
        ramp.aurora[i]=Color(math.floor(65+164*f),math.floor(237-133*f),math.floor(193+62*math.sin(math.pi*f)),236)
        ramp.pulse[i]=Color(fade(x),fade(y),fade(z),math.floor(236*f))
        ramp[i]=Color(fade(x),fade(y),fade(z),math.floor(199+55*glow))
        local light=0.03+0.81*f
        local function lift(c) return math.floor(c+(255-c)*light) end
        local function silk(c,d)
            local tone=c+(d-c)*0.58*f*f
            return math.floor(tone+(255-tone)*(0.04+0.59*f*f*f))
        end
        ramp.silk[i]=Color(silk(r,r2),silk(g,g2),silk(b,b2),math.floor(98+155*f))
        ramp.halo[i]=Color(r,g,b,math.floor(8+70*f*f))
        ramp.bloom[i]=Color(r,g,b,math.floor(10+28*f))
        ramp.core[i]=Color(lift(r),lift(g),lift(b),math.floor(102+153*f))
        local function thread(c) return math.floor(c+(255-c)*(0.08+0.38*f*f)) end
        ramp.hair[i]=Color(thread(r),thread(g),thread(b),math.floor(106+144*f))
    end
    -- Smooth material: every alpha sample keeps identical RGB, unlike the old rainbow ramp.
    local rr,gg,bb=r,g,b
    for i=0,64 do
        local f=i/64
        ramp.smooth[i]=Color(rr,gg,bb,math.floor(252*f+0.5))
        ramp.air[i]=Color(rr,gg,bb,math.floor(72*f+0.5))
        local l=f*0.44
        local function lift(c) return math.floor(c+(255-c)*l+0.5) end
        ramp.sparkShine[i]=Color(lift(rr),lift(gg),lift(bb),math.floor(248*f*f+0.5))
    end
    ramp.scale=function(c,value)
        local t=channels[c]
        return nativeColor(t[1],t[2],t[3],math.floor(t[4]*value*0.01+0.5))
    end
    Combat.ramps[tint]=ramp
    return tint
end
Combat.zonePaint={
    spark=Combat.tone(95,236,255,225,165,125,255),double=Combat.tone(186,142,255,232,74,231,255),
    field=Combat.tone(93,255,182,224,165,125,255),echo=Combat.tone(98,185,255,230,74,231,255),
    pull=Combat.tone(255,199,97,215,255,126,165),warn=Combat.tone(255,113,102,245,255,126,165),
    inner=Color(7,14,30,225),shadow=Color(2,5,16,92),glass=Color(9,16,33,240),cool=Color(26,38,57,238)
}
do
    local H=Engine.hud
    local presets={
        {0x46baff,0x71ebff,0x081422,5,4},
        {0xff496a,0xc0a1ff,0x181329,7,5},
        {0xa8d62d,0xe2ff91,0x181818,0,0},
        {0x67ffcb,0xabfff0,0x10232b,6,6},
        {0xffd77b,0xffebb5,0x181713,0,2},
        {0xff6558,0x78cdff,0x0d1b2b,7,4},
        {0xff494c,0x47f6fd,0x150e20,4,2},
        {0xffb52c,0x79deff,0x192a42,3,3},
        {0xeacd87,0x36eddc,0x041822,5,3},
        {0xffdf55,0xdaf6ff,0x11223a,8,4}
    }
    local function parts(v) return math.floor(v/65536),math.floor(v/256)%256,v%256 end
    local function ink(v,a)
        local r,g,b=parts(v)
        return Color(r,g,b,math.floor(a+0.5))
    end
    local function tone(v,w)
        local r,g,b=parts(v)
        local x,y,z=parts(w)
        return Combat.tone(r,g,b,245,x,y,z)
    end
    function H.selectSkin()
        local n=m.readNumber(m.skin,1,11,1)
        local cfg=presets[n]
        if not cfg then panel.skin=nil return end
        local skin=panel.skin
        if skin and skin.n==n and skin.theme==panel.theme and skin.palette==m.readNumber(m.palette,1,8,8) then return end
        local a,b=cfg[1],cfg[2]
        local custom=m.readNumber(m.palette,1,8,8)~=8
        if custom then
            local r,g,z=panel.r,panel.g,panel.b
            local function bright(v) return math.floor(v+(255-v)*0.43) end
            a=r*65536+g*256+z
            b=bright(r)*65536+bright(g)*256+bright(z)
        end
        local alpha=1-panel.alpha/100
        local bg=cfg[3]
        if m.readNumber(m.palette,1,8,8)~=8 then
            bg=math.floor(4+panel.r*0.21)*65536+math.floor(5+panel.g*0.21)*256+math.floor(8+panel.b*0.21)
        end
        if not cfg.paint then
            local base=Combat.zonePaint
            cfg.paint={spark=tone(cfg[2],cfg[1]),double=tone(cfg[1],cfg[2]),field=tone(cfg[1],0xfff4dd),echo=tone(cfg[1],cfg[2]),
                pull=tone((n==5 or n==8 or n==9 or n==10) and 0x7be6ff or 0xffcf78,cfg[2]),warn=base.warn,inner=base.inner,shadow=base.shadow,glass=base.glass,cool=base.cool}
        end
        local light=panel.sheen*alpha/100
        local film=math.min(1,panel.alpha/18)
        local surface=alpha*(1-0.22*film*light)
        panel.skin={n=n,palette=m.readNumber(m.palette,1,8,8),theme=panel.theme,a=ink(a,255),b=ink(b,255),r=cfg[4],tile=cfg[5],
            bg=ink(bg,255*surface),soft=ink(bg,154*surface),fill=ink(a,56*alpha),rim=ink(a,150*alpha),
            faint=ink(custom and b or 0xffffff,74*alpha),opaque=ink(0x0b121e,235),paint=cfg.paint,
            free=n==3 or n==4 or n==5 or n==10,cyan=ink(custom and a or 0x5bcaff,245),pink=ink(custom and b or 0xde66ca,245),
            mist=ink(bg,186*surface),edge=ink(custom and a or b,(custom and 177 or 87)*alpha),edgeB=ink(b,76*alpha),dimEdge=ink(a,(custom and 52 or 21)*alpha),contour=ink(b,(custom and 188 or 153)*alpha),
            tl=ink(a,96*light),tr=ink(custom and b or 0xffffff,47*light),bl=ink(bg,65*light),br=ink(b,74*light),
            dark=ink(0x01050b,120*alpha),tray=ink(0x010409,164*alpha),accent=ink(b,66*alpha),
            yellow=ink(0xfcee58,255),pearl=ink(b,36*light),foil=ink(a,83*light),glaze=ink(b,21*light),sweep=ink(b,102*light),sweepAlt=ink(a,89*light),
            veil=ink(0x030916,202*alpha),rail=ink(b,112*alpha),frame=ink(a,186*alpha)}
    end
    function H.native(name,...)
        local fn=Render and Render[name]
        if not fn or panel.unsupported and panel.unsupported[name]==fn then return false end
        local result=fn(...)
        if result~=false then return true end
        panel.unsupported=panel.unsupported or {}
        panel.unsupported[name]=fn
        return false
    end
    function H.pixelBox(x,y,w,h,r)
        if w<=0 or h<=0 then return end
        local l,t=math.floor(x+0.5),math.floor(y+0.5)
        local u,v=math.floor(x+w+0.5),math.floor(y+h+0.5)
        if u<=l or v<=t then return end
        return l,t,u,v,math.max(0,math.min(r or 0,(u-l)*0.5,(v-t)*0.5))
    end
    function H.fill(x,y,w,h,c,r)
        local l,t,u,v,rad=H.pixelBox(x,y,w,h,r)
        if l then R.filled_rect(Vec2(l,t),Vec2(u,v),c,rad) end
    end
    function H.frost(p,q,r,tag)
        if not panel.blur or panel.blur<=0 or panel.alpha<=0 or panel.alpha>=100 or tag and not panel.tagBlur then return false end
        local fn=Render and Render.Blur
        if not fn or panel.blurFn==fn and panel.blurRetry and Data.curtime<panel.blurRetry then return false end
        local w,h=q.x-p.x,q.y-p.y
        if w<2 or h<2 then return false end
        r=math.max(0,math.min(r or 0,w*0.5,h*0.5))
        local l,t,u,v,rad=H.pixelBox(p.x,p.y,w,h,r)
        if not l or u-l<2 or v-t<2 then return false end
        local areas=panel.blurAreas
        if areas then
            for i=1,panel.blurUsed do
                local area=areas[i]
                local inset=math.max(0,area.r-rad)
                if (not area.tag or tag) and l>=area.l+inset and t>=area.t+inset and u<=area.u-inset and v<=area.v-inset then return true end
            end
        end
        local budget=tag and "blurTagLeft" or "blurLeft"
        if (panel[budget] or 0)<=0 then return false end
        local power=(panel.deepBlur and math.sqrt(panel.blur) or panel.blur)*(tag and 0.96 or 1)
        local alpha=math.min(1,panel.alpha/12,(100-panel.alpha)/12)
        local flags=Enum.DrawFlags and Enum.DrawFlags.RoundCornersAll or 0
        local result=fn(Vec2(l,t),Vec2(u,v),power,alpha,rad,flags)
        panel.blurFn=fn
        if result~=false then
            panel.blurRetry=nil
            panel[budget]=panel[budget]-1
            if areas then
                panel.blurUsed=panel.blurUsed+1
                local area=areas[panel.blurUsed] or {}
                area.l,area.t,area.u,area.v,area.r,area.tag=l,t,u,v,rad,tag
                areas[panel.blurUsed]=area
            end
            return true
        end
        panel.blurRetry=Data.curtime+2
        return false
    end
    -- Each shadow is clipped by the very same rounded geometry as the glass.
    -- Reserve independent budgets for primary panels and small labels.
    function H.shadow(p,q,r,depth,tag)
        if not panel.shadowStrength or panel.shadowStrength<=0 or not depth or depth<=0 then return end
        local l,t,u,v,rad=H.pixelBox(p.x,p.y,q.x-p.x,q.y-p.y,r)
        if not l or u-l<2 or v-t<2 then return end
        local budget=tag and "shadowTagLeft" or "shadowLeft"
        if (panel[budget] or 0)<=0 then return end
        local spread=math.max(1,math.min(44,depth*panel.spread))
        local areas=panel.shadowAreas
        if areas then
            for i=1,panel.shadowUsed do
                local area=areas[i]
                if area.l==l and area.t==t and area.u==u and area.v==v and area.r==rad then return end
            end
        end
        panel[budget]=panel[budget]-1
        if areas then
            panel.shadowUsed=panel.shadowUsed+1
            local area=areas[panel.shadowUsed] or {}
            area.l,area.t,area.u,area.v,area.r=l,t,u,v,rad
            areas[panel.shadowUsed]=area
        end
        local function layer(dy,c,soft)
            local flags=Enum.DrawFlags and Enum.DrawFlags.ShadowCutOutShapeBackground
            if flags and Render and Render.Shadow and panel.shortShadow~=Render.Shadow then
                if H.native("Shadow",Vec2(l,t),Vec2(u,v),c,math.max(1,soft),rad,flags,Vec2(0,dy)) then return true end
                panel.shortShadow=Render.Shadow
                if panel.unsupported then panel.unsupported.Shadow=nil end
            end
            return H.native("Shadow",Vec2(l,t),Vec2(u,v),c,math.max(1,soft),rad)
        end
        local shift=math.min(8,spread*0.23)
        if layer(0,panel.ambient,spread) then
            if panel.shadowQuality then layer(shift,panel.penumbra,spread*0.59) end
            layer(math.min(3,shift*0.5+0.7),panel.contact,spread*0.28)
        else
            -- Older renderers: low-alpha rounded silhouettes, no polygon/triangle mask.
            -- Native compositor blur is not simulated; this is only the shadow fallback.
            local bands=panel.shadowQuality and 4 or 2
            for i=1,bands do
                local f=(bands-i+1)/bands
                local margin=math.max(1,spread*f*0.46)
                local dy=shift*(1-f*0.4)
                local ink=panel.shadowFallback[math.min(4,math.ceil(i*4/bands))]
                local screen=R.screen_size
                local x,y=l-margin,t-margin+dy
                local right,bottom=u+margin,v+margin+dy
                if screen then
                    x,y=math.max(0,x),math.max(0,y)
                    right,bottom=math.min(screen.x,right),math.min(screen.y,bottom)
                end
                -- Draw outside the opaque part of the panel so the fallback
                -- never changes the configured fill opacity. Rounded strip
                -- ends meet at the corners; no triangle masks.
                local function stripe(a,b,c,d)
                    if c>a and d>b then H.fill(a,b,c-a,d-b,ink,math.min(margin*0.52,(c-a)*0.5,(d-b)*0.5)) end
                end
                stripe(x,y,right,math.min(t,bottom))
                stripe(x,math.max(v,y),right,bottom)
                stripe(x,math.max(t,y),math.min(l,right),math.min(v,bottom))
                stripe(math.max(u,x),math.max(t,y),right,math.min(v,bottom))
            end
        end
    end
    function H.surface(x,y,w,h,k,r,blur,depth)
        local s=panel.skin
        if not s or panel.alpha>=100 then return end
        local l,t,u,v,rad=H.pixelBox(x,y,w*k,h*k,r*k)
        if not l then return end
        local p,q=Vec2(l,t),Vec2(u,v)
        if depth then H.shadow(p,q,rad,depth*k,blur=="tag") end
        local frosted=blur and H.frost(p,q,rad,blur=="tag")
        if frosted then
            local a=math.floor(54*panel.blur*(1-panel.alpha/100))
            R.filled_rect(p,q,Color(106,145,192,a),rad)
        end
        if not panel.glass or panel.sheen<=0 then return end
        Engine.hud.wash(l,t,u-l,v-t,rad,s.tl,s.tr,s.bl,s.br,panel.theme.fade)
        if u-l>=46*k and v-t>=20*k then
            -- A continuous inset glass reflection, clipped to the same corner radius.
            local inset=math.max(1.5,k*1.6)
            local fade=panel.theme.fade
            Engine.hud.wash(l+inset,t+inset,u-l-inset*2,v-t-inset*2,math.max(0,rad-inset),
                panel.theme.shine,fade,fade,panel.theme.lineBottom,fade)
        end
    end
    function H.segment(a,b,c,w)
        if not a or not b then return false end
        local dx,dy=b.x-a.x,b.y-a.y
        if dx*dx+dy*dy<0.0001 then return true end
        local line=H.stroke()
        if line then
            if line==panel.checked then line(a,b,c,w) return true end
            if H.testStroke(line,a,b,c,w) then return true end
        end
        if H.native("PolyLine",{a,b},c,w) then return true end
        -- Legacy compatibility: joined pixels along slanted segments.
        local half=w*0.5
        if math.abs(dx)<0.001 then H.fill(a.x-half,math.min(a.y,b.y),w,math.abs(dy),c,0) return true end
        if math.abs(dy)<0.001 then H.fill(math.min(a.x,b.x),a.y-half,math.abs(dx),w,c,0) return true end
        local length=math.sqrt(dx*dx+dy*dy)
        local steps=math.max(1,math.ceil(length/math.max(0.7,w*0.49)))
        for i=0,steps do
            local f=i/steps
            H.fill(a.x+dx*f-half,a.y+dy*f-half,w,w,c,half)
        end
        return true
    end
    local function rimColor(ink,phase)
        local cache=panel.edgeInks[ink]
        if not cache then
            local r,g,b,a=ink.r or ink[1],ink.g or ink[2],ink.b or ink[3],ink.a or ink[4]
            if not r or not g or not b then return ink end
            cache={r=r,g=g,b=b,a=a or 180}
            panel.edgeInks[ink]=cache
        end
        local index=math.floor(0.5+32*(0.5+0.5*math.cos(phase)))
        if not cache[index] then
            local f=index/32*panel.edgePower
            local function mix(x) return math.floor(x+(255-x)*0.32*f+0.5) end
            cache[index]=Color(mix(cache.r),mix(cache.g),mix(cache.b),math.floor(cache.a*(1-0.18*panel.edgePower+0.18*f)))
        end
        return cache[index]
    end
    function H.outline(l,t,u,v,r,c,w,quiet)
        if not c or u-l<2 or v-t<2 then return false end
        w=math.min(math.max(1,w or 1),math.min(u-l,v-t)*0.44)
        local half=w*0.5
        local a,b,z,j=l+half,t+half,u-half,v-half
        local rr=math.max(0,math.min(r-half,(z-a)*0.5,(j-b)*0.5))
        local key=string.format("%.2f/%.2f/%.2f/%.2f/%.2f",a,b,z,j,rr)
        if panel.outlines and panel.outlines[key] then return true end
        if panel.outlines then panel.outlines[key]=true end
        local p,q=Vec2(a,b),Vec2(z,j)
        if panel.edgeMotion and not quiet and u-l>=40 and v-t>=14 then
            local phase=Data.curtime*panel.edgeRate*1.52
            local tl,tr,bl,br=rimColor(c,phase),rimColor(c,phase-1.570796),rimColor(c,phase+1.570796),rimColor(c,phase-3.141593)
            if H.native("OutlineGradient",p,q,tl,tr,bl,br,rr,0,w) then return true end
            c=tl
        end
        if H.native("Rect",p,q,c,rr,0,w) then return true end
        if H.native("OutlineGradient",p,q,c,c,c,c,rr,0,w) then return true end
        if rr<0.6 then
            local p1,p2,p3,p4=Vec2(a,b),Vec2(z,b),Vec2(z,j),Vec2(a,j)
            H.segment(p1,p2,c,w) H.segment(p2,p3,c,w)
            H.segment(p3,p4,c,w) H.segment(p4,p1,c,w)
        else
            local corners={{z-rr,b+rr,-math.pi/2},{z-rr,j-rr,0},{a+rr,j-rr,math.pi/2},{a+rr,b+rr,math.pi}}
            local first,prev
            local steps=math.max(4,math.ceil(rr*math.pi/5))
            for _,corner in ipairs(corners) do
                for n=0,steps do
                    local angle=corner[3]+n*math.pi/(2*steps)
                    local next=Vec2(corner[1]+rr*math.cos(angle),corner[2]+rr*math.sin(angle))
                    if prev then H.segment(prev,next,c,w) end
                    first=first or next prev=next
                end
            end
            if prev and first then H.segment(prev,first,c,w) end
        end
        return true
    end
    function H.bevel(x,y,w,h,k,r,lit,quiet,edge)
        local s=panel.skin
        if not s or panel.alpha>=100 then return end
        local l,t,u,v,rad=H.pixelBox(x,y,w*k,h*k,r*k)
        if not l or u-l<2 or v-t<2 then return end
        H.outline(l,t,u,v,rad,edge or lit and s.b or s.contour,math.max(1,k*0.95),quiet)
        if panel.glass and panel.sheen>0 and w>=130 and h>=50 then
            local inset=math.max(1.6,2*k)
            H.outline(l+inset,t+inset,u-inset,v-inset,math.max(0,rad-inset),
                panel.theme.lineBottom,math.max(1,0.75*k),true)
        end
    end
    -- Exact horizontal safe span for content next to a rounded corner.
    function H.safeSpan(w,h,r,y,height,pad)
        local near=math.max(0,math.min(y,h-y-height))
        local inset=0
        if r>near then inset=r-math.sqrt(math.max(0,r*r-(r-near)^2)) end
        return inset+(pad or 0),w-inset-(pad or 0)
    end
    function H.checkMark(cx,cy,size,k,tint,f)
        if size<=0 then return end
        f=math.max(0,math.min(1,f or 1))
        if f<=0 then return end
        local thick=math.max(1.15,math.min(1.55*k,size*0.18))
        local a=Vec2(cx-size*0.46,cy-size*0.02)
        local b=Vec2(cx-size*0.13,cy+size*0.31)
        local c=Vec2(cx+size*0.46,cy-size*0.31)
        local function lerp(p,q,t) return Vec2(p.x+(q.x-p.x)*t,p.y+(q.y-p.y)*t) end
        H.segment(a,lerp(a,b,math.min(1,f/0.35)),tint,thick)
        if f>0.35 then H.segment(b,lerp(b,c,(f-0.35)/0.65),tint,thick) end
    end
    function H.readyGlow(actor,slot,ab,known,cd,enabled)
        if not ab or not known then return end
        local map=actor.hudTimers
        if not map then map={} actor.hudTimers=map end
        local v=map[slot]
        if not v or v.ref~=ab then
            if cd>0 then map[slot]={at=now,cd=cd,ref=ab} else map[slot]=nil end
            return
        end
        if cd>0 then v.at,v.cd,v.ready=now,cd,nil return end
        if not enabled or now<v.at or now-v.at>0.65 then map[slot]=nil return end
        if not v.ready then
            if v.cd>0.45 then map[slot]=nil return end
            v.ready=now
        end
        local f=1-(now-v.ready)/0.28
        if f<=0 then map[slot]=nil return end
        return f*f
    end
    function H.stroke()
        local f=Render and Render.Line
        if f and f~=panel.badLine and f~=panel.rejectedNative then return f end
        if R.line and R.line~=panel.badLine and R.line~=panel.rejectedLib and R.line~=panel.rejectedNative then return R.line end
    end
    function H.testStroke(line,p,q,c,w)
        while line do
            local res=line(p,q,c,w)
            if res~=false then panel.checked=line return line end
            if Render and line==Render.Line then panel.rejectedNative=line
            else panel.rejectedLib=line end
            line=H.stroke()
        end
    end
    function H.updateMotion(live,target,ttl,lock)
        local t=Data.curtime
        local v=panel.events
        local owner=live and clone.ref or nil
        local value=target and math.min(100,math.max(0,hp(target))) or 0
        if not v or v.owner~=owner or t<v.at or t-v.at>0.6 then
            v={owner=owner,at=t,hp=value,trail=value}
            panel.events=v
        end
        local dt=t-v.at
        local speed=panel.motion
        if target~=v.target then
            v.target,v.start,v.trail,v.lastHit=target,t,value,nil
        elseif value<v.hp then
            v.lastHit=t
            v.trail=math.max(v.hp,v.trail)
        elseif value>v.hp then
            v.trail=value
        end
        local action=live and clone.action or ""
        if action~=v.action then
            if v.action and panel.signals then v.changed=t end
            v.action=action
        end
        v.response=panel.signals and v.changed and math.max(0,1-(t-v.changed)*speed/0.46) or 0
        v.at,v.hp=t,value
        if not panel.glint or not target or not m.damageTrail() then
            v.trail=value
        elseif v.lastHit and (t-v.lastHit)*speed>0.14 then
            v.trail=value+(v.trail-value)*math.exp(-dt*speed*8)
        end
        local enabled=panel.glint and m.lockLight()
        if v.lock~=lock then
            v.lock,v.lockStart=lock,t
            if lock and target==lock.u then v.start=t end
        end
        v.capture=enabled and lock and math.max(0,1-(t-v.lockStart)*speed/0.58) or 0
        v.acquire=enabled and target and math.max(0,1-(t-v.start)*speed/0.54) or 0
        v.alarm=live and ttl>0 and ttl<=3 and m.expiryLight() or false
    end
    function H.shimmer(x,y,w,k,rate,color,size)
        if not panel.sweep or not panel.shine or w<8 or panel.alpha>=100 then return end
        local phase=Data.curtime*rate*panel.motion
        local s=panel.skin
        color=s and (color==s.a and s.sweepAlt or s.sweep) or panel.theme.lit
        local mode=panel.beam
        if mode==1 then
            local n=panel.skin and panel.skin.n
            mode=(n==7 or n==3) and 3 or (n==2 or n==4) and 4 or (n==8 or n==9) and 5 or 2
        end
        local h=math.max(1,(size or 1.4)*k)
        local half=math.min(w*0.2,24)*k
        local function sweep(u,span,spanH,tint)
            local left=x+(w*k-span*2)*u
            Combat.gradient(left,y,span,spanH,panel.theme.fade,tint,0)
            Combat.gradient(left+span,y,span,spanH,tint,panel.theme.fade,0)
        end
        local wave=0.5-0.5*math.cos(6.283185*phase)
        if mode==3 then
            local u=phase%1
            local fade=math.sin(math.pi*u)^2
            if fade>0.04 then sweep(u,half*0.65*fade,h,color) end
        elseif mode==4 then
            sweep(wave*0.48,half*0.69,h,color)
            sweep(1-wave*0.48,half*0.69,h,s and s.sweepAlt or panel.theme.lit)
        elseif mode==5 then
            sweep(0.5,w*k*(0.14+wave*0.33),h*(0.6+wave*0.4),color)
        else sweep(wave,half,h,color) end
    end
    -- All moving highlights stay inside the actual filled portion. Progress values never change.
    local function flowColor(base,level)
        local r,g,b=base.r or base[1],base.g or base[2],base.b or base[3]
        if not r or not g or not b then r,g,b=200,222,255 end
        local key=(r*65536+g*256+b)*16+level
        local cache=panel.barInks
        local c=cache[key]
        if c then return c end
        if panel.barInkCount>=160 then cache={} panel.barInks=cache panel.barInkCount=0 end
        local mix=0.36+0.38*level/15
        c=Color(math.floor(r+(255-r)*mix),math.floor(g+(255-g)*mix),math.floor(b+(255-b)*mix),math.floor(174*panel.barPower*level/15))
        cache[key]=c
        panel.barInkCount=panel.barInkCount+1
        return c
    end
    function H.flow(x,y,w,h,k,c,seed,segment)
        if not panel.barMotion or panel.barBudget<1 or w*k<1.6 or h*k<0.7 then return end
        local mode=panel.barMode
        local n=panel.skin and panel.skin.n or 11
        if mode==1 then mode=(n==2 or n==9 or n==11) and 3 or (n==3 or n==7 or n==8) and 5 or (n==5 or n==10) and 4 or 2 end
        local time=Data.curtime*panel.barSpeed
        local phase=(time*0.52+(seed or 0))%1
        local W,Hh=w*k,h*k
        -- Short or segmented strips receive a moving tint without bridging gaps.
        if segment or mode==4 or W<7 then
            local pulse=0.5+0.5*math.cos(6.283185*(phase-(mode==4 and 0 or 0.25)))
            local level=math.floor(15*pulse^2)
            if level>=3 then
                local pad=Hh>=4 and math.min(0.65*k,W*0.15) or 0
                H.fill(x+pad,y,W-2*pad,Hh,flowColor(c,level),math.min(Hh/2,1.3*k))
                panel.barBudget=panel.barBudget-1
            end
            return
        end
        local half=math.min(W*0.43,math.max(2*k,math.min(24*k,W*0.24)*panel.barSize))
        local function crest(turn,brightness)
            if panel.barBudget<2 then return end
            local center=(W+2*half)*turn-half
            if center+half<=0 or center-half>=W then return end
            -- Clip both halves separately: no light outside the bar, even on a nearly empty timer.
            local function piece(l,r,a,b)
                l,r=math.max(l,0),math.min(r,W)
                if r-l<0.6 then return end
                local c1=flowColor(c,math.max(0,math.min(15,math.floor(a(l)*brightness*15+0.5))))
                local c2=flowColor(c,math.max(0,math.min(15,math.floor(b(r)*brightness*15+0.5))))
                if panel.gradient and not panel.flat then
                    Combat.gradient(x+l,y,r-l,Hh,c1,c2,math.min(Hh/2,(r-l)*0.5))
                else
                    H.fill(x+l,y,r-l,Hh,flowColor(c,math.floor(brightness*7)),math.min(Hh/2,(r-l)*0.5))
                end
                panel.barBudget=panel.barBudget-1
            end
            local function rise(v)return math.max(0,1-(center-v)/half) end
            local function fall(v)return math.max(0,1-(v-center)/half) end
            piece(center-half,center,rise,rise)
            piece(center,center+half,fall,fall)
        end
        if mode==3 then
            crest(phase,1)
            crest((phase+0.53)%1,0.64)
        elseif mode==5 then
            half=math.max(1.5*k,half*0.58)
            crest(phase,0.91)
            crest((phase+0.24)%1,0.68)
            crest((phase+0.48)%1,0.42)
        else crest(phase,1) end
    end
    function H.pen(x,y,k)
        local s=panel.skin
        local p={s=s}
        function p.box(l,t,w,h,c,r)
            if w<=0 or h<=0 then return end
            H.fill(x+l*k,y+t*k,w*k,h*k,c,(r or 0)*k)
        end
        local line=H.stroke()
        function p.line(l,t,u,v,c,w)
            if not line then return end
            local start,finish=Vec2(x+l*k,y+t*k),Vec2(x+u*k,y+v*k)
            local thick=math.max(1,(w or 1)*k)
            if line~=panel.checked then
                line=H.testStroke(line,start,finish,c,thick)
            else line(start,finish,c,thick) end
        end
        function p.ring(cx,cy,r,f,c,w)
            if f<=0 then return end
            if H.native("Circle",Vec2(x+cx*k,y+cy*k),r*k,c,math.max(1,w*k),270,math.min(1,f),false,64) then return true end
            if not line then return end
            local unit=H.dial
            if not unit then
                unit={}
                for j=0,48 do
                    local angle=j*math.pi/24
                    unit[j]={math.sin(angle),-math.cos(angle)}
                end
                H.dial=unit
            end
            local edge=math.min(1,f)*48
            for j=1,math.ceil(edge) do
                local v,u=unit[j-1],unit[j]
                local t=math.min(1,edge-j+1)
                p.line(cx+r*v[1],cy+r*v[2],cx+r*(v[1]+(u[1]-v[1])*t),cy+r*(v[2]+(u[2]-v[2])*t),c,w)
            end
            return line~=nil
        end
        function p.segments(l,t,w,h,count,f,c)
            local gap=math.max(1/k,1.3)
            local size=(w+gap)/count
            for j=0,count-1 do
                p.box(l+j*size,t,size-gap,h,s.faint)
                local fill=(size-gap)*math.max(0,math.min(1,f*count-j))
                p.box(l+j*size,t,fill,h,c)
                H.flow(x+(l+j*size)*k,y+t*k,fill,h,k,c,-j*0.085+t*0.007,true)
            end
        end
        function p.rail(l,t,w,f,c)
            f=math.max(0,math.min(1,f))
            p.box(l,t,w,2,s.faint,1)
            p.box(l,t,w*f,2,c,1)
            H.flow(x+l*k,y+t*k,w*f,2,k,c,t*0.011)
        end
        function p.frame(w,h,accent,small,deferred)
            local n=s.n
            local a=accent or s.a
            local box=p.box
            if s.free and small and n~=4 and n~=10 then
                if n~=5 then box(0,0,w,h,s.tray,1) end
                Combat.gradient(x,y,w*k*.5,h*k,panel.theme.fade,s.bg,0)
                Combat.gradient(x+w*k*.5,y,w*k*.5,h*k,s.bg,panel.theme.fade,0)
            else box(0,0,w,h,s.bg,s.r) end
            if n==1 then box(3,5,1.5,h-10,a,0.75)
            elseif n==2 then
                Combat.gradient(x+8*k,y+2*k,(w-16)*k,1.4*k,a,s.b,0.7*k)
                H.shimmer(x+8*k,y+2*k,w-16,k,0.48,s.b,1.4)
            elseif n==3 and small then
                Combat.gradient(x+6*k,y+2*k,(w/2-6)*k,1.3*k,s.cyan,s.pink,0.65*k)
                Combat.gradient(x+w*k/2,y+2*k,(w/2-6)*k,1.3*k,s.pink,s.a,0.65*k)
            elseif n==3 and not small then
                Combat.gradient(x+3*k,y+3*k,(w/2-3)*k,1.6*k,s.cyan,s.pink,0)
                Combat.gradient(x+w*k/2,y+3*k,(w/2-3)*k,1.6*k,s.pink,s.a,0)
            elseif n==4 then
                box(7,h-3,w-14,1.4,a,0.7)
            elseif n==6 then box(3,5,1.5,h-10,a,0.75)
            elseif n==7 then box(3,5,1.4,h-10,a,0.7)
            elseif n==8 then box(7,2,w-14,1.3,a,0.65)
            elseif n==10 then box(6,2,w-12,1.3,a,0.65) end
            if not deferred then H.bevel(x,y,w,h,k,s.r,panel.active) end
            if panel.shine and not s.free then
                local pad=math.max(2,s.r)
                Combat.gradient(x+pad*k,y+2*k,(w-2*pad)*k,k,panel.theme.shine,panel.theme.fade,0)
            end
        end
        return p
    end
    function H.focusSweep(x,y,w,k,remaining,tint)
        if remaining<=0 or w<6 then return end
        local u=1-remaining
        local span=w*k
        local half=span*(0.05+0.18*math.sin(math.pi*u))
        local left=x+(span-2*half)*(1-remaining*remaining)
        local height=math.max(1,k*1.35)
        local fade=panel.theme.fade
        tint=panel.skin and panel.skin.sweep or panel.theme.lit
        Combat.gradient(left,y,half,height,fade,tint,0)
        Combat.gradient(left+half,y,half,height,tint,fade,0)
    end
    function H.lockBadge(x,y,w,k,card)
        local s=panel.skin
        local tint=card.tint
        local h=card.h
        local r=math.min(11,s and math.max(4,s.r+3) or 11)*k
        local p,q=Vec2(x,y),Vec2(x+w*k,y+h*k)
        if panel.alpha<100 then
            H.shadow(p,q,r,6*k,true)
            if panel.tagBlur then H.frost(p,q,r,true) end
            R.filled_rect(p,q,s and s.veil or panel.theme.well,r)
            R.filled_rect(p,q,s and s.bg or panel.theme.tray,r)
            if s then H.bevel(x,y,w,h,k,r/k,false)
            else H.outline(x,y,x+w*k,y+h*k,r,panel.theme.contour,math.max(1,k)) end
            H.reflection(x+7*k,y+2,w-14,18,k,0.22)
        end
        local pen=H.pen(x,y,k)
        pen.box(7,7,30,30,panel.theme.well,7)
        if not card.icon or not H.paintIcon(card.icon,x+8*k,y+8*k,28*k,28*k,colors.white,6*k) then
            pen.line(13,19,13,13,tint,1.5)
            pen.line(13,13,19,13,tint,1.5)
            pen.line(25,13,31,13,tint,1.5)
            pen.line(31,13,31,19,tint,1.5)
            pen.line(13,25,13,31,tint,1.5)
            pen.line(13,31,19,31,tint,1.5)
            pen.line(25,31,31,31,tint,1.5)
            pen.line(31,31,31,25,tint,1.5)
        end
        local lineW=w-49
        pen.box(43,h-7,lineW,2,panel.theme.contour,1)
        local fill=lineW*card.step/6
        if fill>0 then
            pen.box(43,h-7,fill,2,card.stageTint or tint,1)
            if panel.events.capture>0 then
                H.focusSweep(x+43*k,y+(h-7)*k,fill,k,panel.events.capture,tint)
            else H.shimmer(x+43*k,y+(h-7)*k,fill,k,0.65,card.stageTint or tint,1.4) end
        end
    end

    function H.waveText(str,full)
        if not str or not full then return false end
        if str==full then return true end
        local prefix=str:match("^(.-)…$")
        return prefix and #prefix>0 and full:sub(1,#prefix)==prefix
    end
    function H.zoneText(str,x,y,px,tint,offset,shadow)
        px=math.max(1,math.floor(px+0.5))
        x,y=math.floor(x+0.5),math.floor(y+0.5)
        shadow=H.textShadow(shadow,shadow)
        if offset then
            tint=H.letterTint(tint,true)
            if H.letters(str,x,y,px,tint,true,offset,shadow) then return end
            tint=H.animateInk(tint,true,offset)
        end

        H.drawLetterShadow(font,px,x,y,str,shadow)
        Engine.hud.drawText(font,px,Vec2(x,y),str,tint,{true,true})
    end
    function H.reflection(x,y,w,h,k,offset)
        if not panel.reflex or w<8 or h<2 then return end
        local s=panel.skin
        local phase=(Data.curtime*panel.motion*0.27+offset)%1
        local u=0.5-0.5*math.cos(phase*6.2831853)
        local half=math.min(32,w*0.23)
        local cx=x+k*(half+(w-2*half)*u)
        local fade=panel.theme.fade
        local tint=s and s.glaze or panel.theme.reflection
        local hh=h*k
        -- Wide soft surface caustic and a narrower second reflection stay inside the header.
        Engine.hud.wash(cx-half*k,y,half*k,hh,0,fade,tint,fade,fade,fade)
        Engine.hud.wash(cx,y,half*k,hh,0,tint,fade,fade,fade,fade)
        local inner=half*k*0.31
        if inner>1 and hh>3 then
            local pearl=s and s.pearl or panel.theme.sky
            Engine.hud.wash(cx-inner,y,inner,hh*0.48,0,fade,pearl,fade,fade,fade)
            Engine.hud.wash(cx,y,inner,hh*0.48,0,pearl,fade,fade,fade,fade)
        end
    end
    function H.corner()
        local n=panel.skin and panel.skin.n
        return (n==1 or n==5 or n==8 or n==9) and 0.5 or (n==3 or n==7) and 0.135 or 0.26
    end
    function H.socket(id,x,y,side,accent,progress,hot,muted)
        local s=panel.skin
        local ratio=H.corner()
        local round=ratio==0.5
        local d=math.max(1,math.floor(side+0.5))
        local l,t=math.floor(x+0.5),math.floor(y+0.5)
        local r=d*ratio
        local line=math.max(1,math.floor(d*0.052+0.5))
        local gap=math.max(2,math.floor(d*0.098+0.5))
        local sz=d-2*gap
        local p,q=Vec2(l,t),Vec2(l+d,t+d)
        if hot and panel.signals and panel.alpha<100 then
            local u=0.5+0.5*math.sin(5.2*Data.curtime*panel.motion)
            local age=math.max(0,Data.curtime-(panel.pinEnter or 0))
            local rise=math.min(1,age*panel.motion*6)
            if (panel.shadowStrength or 0)>0 then H.native("Shadow",p,q,s and s.rail or panel.theme.edge,math.max(1,d*rise*(0.11+0.1*u)),r) end
        end
        local a,b=Vec2(l+line,t+line),Vec2(l+d-line,t+d-line)
        if panel.alpha<100 then
            R.filled_rect(p,q,progress and (s and s.rail or panel.theme.rim) or accent,r)
            R.filled_rect(a,b,s and s.opaque or panel.theme.well,math.max(0,r-line))
            H.outline(l,t,l+d,t+d,r,s and s.contour or panel.theme.contour,math.max(1,side*0.033))
        end
        if not H.paintIcon(texture(id),l+gap,t+gap,sz,sz,muted and colors.dim or colors.white,math.max(0,r-gap)) then
            Engine.hud.drawText(font,math.floor(d*0.49),Vec2(l+d/2,t+d/2),id==W and "W" or id==D and "ДВ" or "E",accent,{true,true})
        end
        if progress and progress>0 then
            local f=math.min(1,progress)
            local w=math.max(1,d*0.055)
            local pad=w/2+0.65
            local ok
            if round then
                ok=H.native("Circle",Vec2(l+d/2,t+d/2),d/2-pad,accent,w,270,f,false,64)
            else
                ok=H.native("RoundedProgressRect",Vec2(l+pad,t+pad),Vec2(l+d-pad,t+d-pad),accent,f,math.max(0,r-pad),w)
            end
            if not ok then
                local a,b=H.safeSpan(d,d,r,d-line-1,line,1)
                local left=math.max(a,gap)
                local right=math.min(b,d-gap)
                local len=math.max(0,right-left)*f
                if len>0 then H.fill(l+left,t+d-line-1,len,line,accent,line/2) end
            end
        end
    end
    function H.zoneLabel(b,k)
        local x,y,w,h=b.x,b.y,b.w,b.h
        local s=panel.skin
        local n=s.n
        local warn=b.tint==s.paint.warn
        local accent=warn and colors.red or (b.id==F or m.readNumber(m.radiusColor,1,6,1)>1) and b.ink or s.a
        local two=b.cd>0
        local side=math.floor((two and 32 or 26)*k+0.5)
        local pad=math.floor((h-side)*0.5+0.5)
        local left=pad+side+math.ceil(5*k)
        local right=w-math.ceil(9*k)
        local radius=math.min(h/2,((n==5 or n==8) and 22 or (n==3 or n==7) and 6 or n==2 and 9 or 12)*k)
        local safeLeft,safeRight=H.safeSpan(w,h,radius,h-4*k,1.6*k,2*k)
        right=math.min(right,safeRight)
        left=math.max(left,safeLeft)
        local p,q=Vec2(x,y),Vec2(x+w,y+h)
        if panel.alpha<100 then
            H.shadow(p,q,radius,8*k,true)
            local frosted=panel.tagBudget>0 and H.frost(p,q,radius,true)
            if frosted then panel.tagBudget=panel.tagBudget-1 end
            R.filled_rect(p,q,frosted and s.mist or s.bg,radius)
            if panel.shine then
                Engine.hud.wash(x+1,y+1,w-2,h-2,math.max(0,radius-1),s.foil,s.pearl,s.dark,s.soft,s.soft)
                local len=w-2*radius
                if len>4 then Combat.gradient(x+radius,y+1,len,math.max(1,k),s.glaze,panel.theme.fade,0) end
            end
            H.bevel(x,y,w/k,h/k,k,radius/k,false)
            local lx=x+left-2*k
            local _,safeTop=H.safeSpan(w,h,radius,3*k,k,2*k)
            local rx=x+math.min(w-4*k,safeTop)
            if rx-lx>8*k then
                local rr=math.min(5*k,(rx-lx)/2)
                if n==1 or n==10 then
                    R.filled_rect(Vec2(lx,y+3*k),Vec2(rx,y+h-3*k),s.dark,rr)
                    H.bevel(lx,y+3*k,(rx-lx)/k,h/k-6,k,rr/k,false)
                elseif n==3 or n==7 then
                    R.filled_rect(Vec2(lx,y+4*k),Vec2(lx+1.5*k,y+h-5*k),s.rail,0)
                elseif n==6 then
                    R.filled_rect(Vec2(lx+2*k,y+4*k),Vec2(rx,y+h-5*k),s.tray,rr)
                    Combat.gradient(lx+3*k,y+4*k,rx-lx-4*k,1.1*k,s.a,s.b,0.5*k)
                elseif n==8 and two then
                    R.filled_rect(Vec2(lx,y+h*0.52),Vec2(rx,y+h-5*k),s.tray,rr)
                elseif n==9 then
                    Combat.gradient(lx+2*k,y+3*k,rx-lx-3*k,k,s.a,s.b,0)
                end
            end
            local edge=math.max(radius,7*k)
            H.reflection(x+edge,y+1,(w-2*edge)/k,12,k,n*0.067)
            if n==2 or n==3 then
                Combat.gradient(x+edge,y+k,w-2*edge,1.3*k,n==2 and s.a or s.cyan,n==2 and s.b or s.pink,0.65*k)
                H.shimmer(x+edge,y+k,(w-2*edge)/k,k,0.39,s.b,1.3)
            end
            if n==6 or n==7 or n==10 then
                local dx=x+left-2*k
                R.filled_rect(Vec2(dx,y+9*k),Vec2(dx+k,y+h-9*k),s.rail,k*0.5)
            end
        end
        H.socket(b.id,x+pad,y+pad,side,accent,b.fraction,false,false)
        local function label(str,cy,size,tint)
            local pixels=math.max(1,math.floor(size*k+0.5))
            local measured=Engine.hud.textSize and Engine.hud.textSize(font,pixels,str)
            if measured and measured.x>right-left then
                pixels=math.max(1,math.floor(pixels*(right-left)/measured.x))
            end
            local cx=math.floor(x+(left+right)*0.5+0.5)
            local py=math.floor(y+h*0.5+cy*k+0.5)
            local shadow=H.textShadow(panel.alpha>=45,k)
            if warn then
                H.drawLetterShadow(font,pixels,cx,py,str,shadow)
                Engine.hud.drawText(font,pixels,Vec2(cx,py),str,tint,{true,true})
            else
                H.zoneText(str,cx,py,pixels,tint,cy>0 and 0.24 or 0.07,shadow)
            end
        end
        local bright=warn or b.id==F or n==1 or n==4 or n==5 or n==9
        label(b.caption,two and -8 or -1.5,16,bright and accent or colors.white)
        if two then label("КД "..math.ceil(b.cd).."с",7,11,bright and s.theme.glassText or accent) end
        if panel.alpha<100 and right-left>=10*k then
            local f=math.max(0,math.min(1,b.fraction or 0))
            local y2=y+h-4*k
            local length=right-left
            local fill=length*f
            R.filled_rect(Vec2(x+left,y2),Vec2(x+right,y2+1.6*k),s.faint,0.8*k)
            if fill>0 then
                if n==3 or n==6 or n==7 or n==8 then
                    local count=n==7 and 12 or 7
                    local spacing=math.max(1,k*0.72)
                    local step=length/count
                    if step>spacing then
                        for j=0,count-1 do
                            local amount=math.max(0,math.min(1,f*count-j))*(step-spacing)
                            if amount>0 then
                                R.filled_rect(Vec2(x+left+j*step,y2),Vec2(x+left+j*step+amount,y2+1.6*k),accent,0.4*k)
                                if not warn then H.flow(x+left+j*step,y2,amount/k,1.6,k,accent,0.44-j*0.05,true) end
                            end
                        end
                    else Combat.gradient(x+left,y2,fill,1.6*k,accent,s.b,0.8*k) end
                else
                    Combat.gradient(x+left,y2,fill,1.6*k,accent,warn and accent or s.b,0.8*k)
                end
                if not warn and n~=3 and n~=6 and n~=7 and n~=8 then H.flow(x+left,y2,fill/k,1.6,k,accent,0.44) end
            end
        end
    end
end
function Combat.pullRadius(ab)
    if not validRef(ab) then return 0 end
    local level=A.GetLevel and A.GetLevel(ab)
    if type(level)~="number" or level~=level or level==math.huge or level==-math.huge then level=nil end
    if level and level<=0 then return 0 end
    local expected=level and 400+400*math.min(4,math.floor(level)) or 0
    local key="rune_pull_radius"
    local function usable(value)
        -- Published per-level data: 800/1200/1600/2000. Some API builds
        -- return the first KV value even for an upgraded Magnetic Field.
        -- Do not let a valid-looking lower-level result shrink the circle.
        return type(value)=="number" and value>=math.max(400,expected) and value<=6000 and value
    end
    local live=A.GetSpecialValueFor and usable(A.GetSpecialValueFor(ab,key))
    if live then return live end
    local indexed=A.GetLevelSpecialValueFor and usable(A.GetLevelSpecialValueFor(ab,key,-1))
    if indexed then return indexed end
    live=A.SpecialValue and usable(A.SpecialValue(ab,key))
    if live then return live end
    if level and A.GetLevelSpecialValueForFloat then
        local exact=usable(A.GetLevelSpecialValueForFloat(ab,key,math.max(0,math.floor(level)-1)))
        if exact then return exact end
    end
    return expected
end
function Combat.drawPull(z)
    local radius=z.pull
    if type(radius)~="number" or radius<=0 then return 0 end
    return radius*m.readNumber(m.runeScale,85,150,100)*0.01
end
function Combat.newSpark(u,mod)
    local caster=Modifier.GetCaster and Modifier.GetCaster(mod)
    local ab=Modifier.GetAbility and Modifier.GetAbility(mod)
    if not caster and validRef(ab) then
        if hero.ability_by_name and ab==hero.ability_by_name[F] then caster=hero.ref
        elseif copy.ability_by_name and ab==copy.ability_by_name[F] then caster=clone.ref
        elseif A.GetOwner then caster=A.GetOwner(ab) end
    end
    if not caster or caster~=hero.ref and caster~=clone.ref then return end
    local source=caster==hero.ref and hero or copy
    if not validRef(ab) then ab=source.ability_by_name and source.ability_by_name[F] end
    if not validRef(ab) or not validRef(u) then return end
    local p=pos(u)
    if not p or p.x~=p.x or p.y~=p.y or p.z~=p.z then return end
    local t=Data.curtime
    local owner=caster==main.ref and main or clone
    if owner.pending and owner.pending.ref==ab and owner.pending.spell then owner.pending.applied=true end
    local start,ends=Combat.zoneTimes(mod,t,special(ab,"duration"),180)
    local radius=Combat.sparkRadius(ab)
    session.orderedSparks=nil
    session.sparks[u]={pos=Vector(p.x,p.y,p.z),r=radius,caster=caster,ab=ab,
        ends=ends,armed=start+armTime(ab),start=start,mod=mod,timeout=ends or t+180}
end
Combat.circle={}
function Combat.ring(z,r,outer,light)
    local key=outer and "orbit" or "points"
    local ring=z[key]
    local p=z.pos
    local planar=not not (z.armed or z.spark or m.fieldPlane())
    if ring and ring.light==light and ring.radius==r and ring.planar==planar and ring.x==p.x and ring.y==p.y and ring.z==p.z then return ring end
    local n=outer and (r>=1800 and 192 or 144) or (z.armed or z.spark) and (light and 64 or 112) or 88
    local unit=Combat.circle[n]
    if not unit then
        unit={}
        for i=1,n do
            local angle=(i-1)*2*math.pi/n-math.pi*0.5
            unit[i]={x=math.cos(angle),y=math.sin(angle)}
        end
        Combat.circle[n]=unit
    end
    ring={radius=r,x=p.x,y=p.y,z=p.z,light=light,planar=planar}
    -- Both Magnetic Field outlines share the same world-space center plane.
    -- Terrain mode is optional and never affects XY distance or spell logic.
    local sample=not planar and World and (World.GetGroundPosition or World.GetGroundZ)
    local step=z.preview and (outer and 4 or 2) or 1
    local heights={}
    for i=1,n,step do
        local v=unit[i]
        local x,y=p.x+r*v.x,p.y+r*v.y
        local height=p.z
        if sample then
            local q
            if World.GetGroundPosition then q=sample(Vector(x,y,p.z))
            else q=sample(x,y) end
            if q then
                local z0=type(q)=="number" and q or q.z
                if type(z0)=="number" and math.abs(z0-p.z)<1400 then height=z0 end
            end
        end
        heights[i]=height
    end
    heights[n+1]=heights[1]
    for i,v in ipairs(unit) do
        local a=i-(i-1)%step
        local h=heights[i] or heights[a]+(heights[a+step]-heights[a])*(i-a)/step
        ring[i]=Vector(p.x+r*v.x,p.y+r*v.y,h)
    end
    z[key]=ring
    return ring
end
function Combat.gradient(x,y,w,h,c1,c2,r)
    Engine.hud.wash(x,y,w,h,r or 0,c1,c2,c1,c2,c2)
end
do
    -- Draw exactly the adjacent edges. A missing projection breaks the strip.
    function Combat.visiblePath(ctx,path,color,width)
        local n=#path
        if n<2 then return true end
        local a=path[1]
        local line=ctx.line
        local pair=ctx.pair
        local limit=ctx.jump or 140
        local prev=a
        for i=2,n do
            local q=path[i]
            if q and prev and (q.x~=prev.x or q.y~=prev.y) and math.abs(q.x-prev.x)<limit and math.abs(q.y-prev.y)<limit then
                if line and panel.checked==line then line(prev,q,color,width)
                else
                    if line then
                        line=Engine.hud.testStroke(line,prev,q,color,width)
                        ctx.line=line
                    end
                    if not line then
                        if not pair then pair={} ctx.pair=pair end
                        pair[1],pair[2]=prev,q
                        if not Engine.hud.native("PolyLine",pair,color,width) then return false end
                    end
                end
            end
            prev=q
        end
        return true
    end
    function Combat.sparkStroke(ctx,path,color,width)
        if #path<2 then return true end
        if not ctx.poly or panel.unsupported and panel.unsupported.PolyLine==ctx.poly then
            return Combat.visiblePath(ctx,path,color,width)
        end
        local strip=ctx.sparkStrip or {}
        ctx.sparkStrip=strip
        local count,prev=0,nil
        local limit=ctx.jump or 140
        local function flush()
            for i=#strip,count+1,-1 do strip[i]=nil end
            if count>=2 then
                if strip[1]~=strip[count] then
                    if not Combat.visiblePath(ctx,strip,color,width) then return false end
                elseif not Engine.hud.native("PolyLine",strip,color,width) then
                    ctx.poly=false
                    if not Combat.visiblePath(ctx,strip,color,width) then return false end
                end
            end
            count=0
            return true
        end
        for i=1,#path do
            local q=path[i]
            if not q or prev and (math.abs(q.x-prev.x)>=limit or math.abs(q.y-prev.y)>=limit) then
                if not flush() then return false end
            end
            if q then
                if count==0 or not prev or q.x~=prev.x or q.y~=prev.y then
                    count=count+1 strip[count]=q
                end
                prev=q
            else prev=nil end
        end
        return flush()
    end
    function Combat.arcSlice(ctx,chain,n,start,len,tint,width)
        if len<=0 or n<2 then return true end
        local p=ctx.ray or {}
        ctx.ray=p
        local a,b=start*n,(start+len)*n
        local function sample(u)
            local j=math.floor(u)
            local f=u-j
            local v,w=chain[j%n+1],chain[j%n+2]
            if f<0.00001 then return v end
            if not v or not w then return false end
            return Vec2(v.x+(w.x-v.x)*f,v.y+(w.y-v.y)*f)
        end
        p[1]=sample(a)
        local count=1
        for j=math.floor(a)+1,math.ceil(b)-1 do
            count=count+1
            p[count]=chain[j%n+1]
        end
        p[count+1]=sample(b)
        for i=#p,count+2,-1 do p[i]=nil end
        return Combat.visiblePath(ctx,p,tint,width)
    end
    function Combat.sparkContour(ctx,chain,colors,fraction)
        local width=math.max(1,ctx.scale*ctx.sparkWidth*1.35)
        local n=#chain-1
        local level=ctx.sparkZoneLevel or ctx.sparkLevel
        local motion=ctx.sparkMotion
        local visibleLevel=motion and motion>=4 and ctx.sparkFXBudget>0 and math.floor(level*0.76+0.5) or level
        local span=ctx.arc and math.min(1,math.max(0,fraction or 0)) or 1
        if ctx.sparkGlow>0 and ctx.sparkHaloTier>0 then
            local power=ctx.sparkGlow
            Combat.sparkStroke(ctx,chain,colors.air[math.ceil(level*0.42*power)],width+3*ctx.scale*power)
        end
        local baseLevel=ctx.arc and span<0.999 and math.max(1,math.floor(visibleLevel*0.38)) or visibleLevel
        if not Combat.sparkStroke(ctx,chain,colors.smooth[baseLevel],width) then return false end
        if ctx.arc and span>0.001 and span<0.999 then
            if not Combat.arcSlice(ctx,chain,n,0,span,colors.smooth[visibleLevel],width) then return false end
        end
        if not motion or motion==1 or motion==3 or ctx.sparkFXBudget<=0 or span<0.045 then return true end
        -- Each light segment stays on the same centreline, in the unexpired arc.
        -- Phase varies by actual world position, so adjacent sparks do not flash in sync.
        ctx.sparkFXBudget=ctx.sparkFXBudget-1
        local size=math.min(ctx.sparkWave,span*0.65)
        local function wave(f,reverse,amplitude)
            local lead=(ctx.sparkPhase+(ctx.sparkOffset or 0)+f)%1
            if reverse then lead=1-lead end
            local head=ctx.arc and (motion==6 and span or lead*(span+size)) or lead+size
            if motion==6 and ctx.arc then amplitude=amplitude*(0.78+0.22*math.cos(ctx.sparkPhase*2*math.pi)) end
            for i=1,10 do
                local a=head-size+size*(i-1)/10
                local b=head-size+size*i/10
                if ctx.arc then a,b=math.max(0,a),math.min(span,b) end
                local strength=math.sin(math.pi*(i-0.5)/10)^2*amplitude*level/64
                if b>a and strength>0.028 then
                    Combat.arcSlice(ctx,chain,n,a,b-a,colors.sparkShine[math.max(1,math.min(64,math.floor(strength*64+0.5)))],width)
                end
            end
        end
        wave(0,false,motion==2 and 0.54 or 0.96)
        if motion==5 then wave(0.5,true,0.82) end
        return true
    end

end
do
    local hues={{115,221,255,170,141,255},{255,132,195,255,215,179},{255,188,68,255,101,61},{52,250,210,65,136,255}}
    local function fade(src,a)
        if a==100 then return src end
        local out={}
        for key,value in pairs(src) do
            if type(key)=="number" or key=="under" or key=="dim" or key=="rim" then
                out[key]=src.scale(value,a)
            elseif type(value)=="table" then
                local row={}
                for j,color in pairs(value) do row[j]=src.scale(color,a) end
                out[key]=row
            end
        end
        return out
    end

    local sparkPairs={{115,221,255,160,169,255},{175,124,255,245,171,255},{255,130,184,255,210,239},
        {255,195,77,255,122,50},{75,248,184,124,235,255},{255,64,78,255,133,109}}
    function Combat.sparkColor(child)
        local mode=child and m.readNumber(m.doubleTone,1,9,1)-1 or m.readNumber(m.sparkTone,1,8,1)
        if mode==0 then return panel.heroSpark end
        if mode==1 then return nil end
        local slot=child and "echoColor" or "mainColor"
        local old=panel[slot]
        local r,g,b,x,y,z
        if mode==8 then
            if child then r,g,b=m.echoInk() else r,g,b=m.sparkInk() end
            x,y,z=math.floor(r*0.68+81),math.floor(g*0.68+81),math.floor(b*0.68+81)
        else
            local c=sparkPairs[mode-1]
            if not c then return nil end
            r,g,b,x,y,z=c[1],c[2],c[3],c[4],c[5],c[6]
        end
        local key=mode*16777216+r*65536+g*256+b
        if not old or old.key~=key then
            if old then Combat.ramps[old.tint]=nil end
            panel.zoneInks=nil
            old={key=key,tint=Combat.tone(r,g,b,245,x,y,z)}
            panel[slot]=old
        end
        return old.tint
    end
    function Combat.zoneInk(ctx,tint)
        local src=Combat.ramps[tint]
        local mode=ctx.color
        if mode>1 and not (ctx.spark and ctx.sparkPalette) and tint~=panel.heroSpark and tint~=panel.cloneSpark and tint~=ctx.paint.warn and tint~=ctx.paint.pull then
            local r,g,b,x,y,z
            if mode==6 then
                r,g,b=ctx.red,ctx.green,ctx.blue
                x,y,z=math.floor(r*.6+102),math.floor(g*.6+102),math.floor(b*.6+102)
            else
                local v=hues[mode-1] or hues[1]
                r,g,b,x,y,z=v[1],v[2],v[3],v[4],v[5],v[6]
            end
            local key=r*65536+g*256+b+mode*16777216
            if panel.hueKey~=key then
                if panel.hue then Combat.ramps[panel.hue]=nil end
                panel.hueKey,panel.hue=key,Combat.tone(r,g,b,245,x,y,z)
            end
            src=Combat.ramps[panel.hue]
        end
        local set=panel.zoneInks
        if not set or set.a~=ctx.alpha or set.hue~=panel.hue then
            set={a=ctx.alpha,hue=panel.hue}
            panel.zoneInks=set
        end
        if not set[src] then set[src]=fade(src,ctx.alpha) end
        return set[src],src
    end
end
function Combat.ray(ctx,chain,n,colors,weight,fraction,sparkLevel)
    local span=ctx.arc and math.min(1,math.max(0,fraction)) or 1
    if span<0.002 then return end
    local function stroke(start,len,tint,size)
        return Combat.arcSlice(ctx,chain,n,start,len,tint,size)
    end
    local w=math.max(1,weight*ctx.pen)
    if ctx.arc then
        local ink=sparkLevel and colors.smooth[sparkLevel] or colors.core[30]
        local edge=sparkLevel and weight or w
        stroke(0,span,ink,edge)
        if sparkLevel or not ctx.lineOn then return end
    end
    if ctx.rate<=0 then return end
    local width=math.min(ctx.length,span)
    local finish=ctx.arc and ((ctx.phase%1)*(span+width)) or ctx.phase%1
    local function section(left,right,ink,size)
        if ctx.arc then left,right=math.max(0,left),math.min(span,right) end
        stroke(left,right-left,ink,size)
    end
    if ctx.glow>0 then
        section(finish-width*0.81,finish-width*0.05,colors.halo[18],w+3.1*ctx.scale*ctx.glow)
    end
    local steps=10
    for i=1,steps do
        local left=finish-width*(steps+1-i)/steps
        local power=math.sin(math.pi*((i-0.5)/steps)^1.65)^1.35
        local ink=power<0.25 and colors.pulse[math.floor(76*power)] or colors.core[math.floor(3+29*power)]
        section(left,left+width/steps,ink,w)
    end
end
function Combat.connectedArc(ctx,z,r,outer,tint,fraction)
    local points=Combat.ring(z,r,outer,ctx.sparkHaloTier==0 and (z.armed or z.spark)~=nil)
    local n=#points
    local chain=ctx.chain
    if not chain then chain={} ctx.chain=chain end
    local bottom
    for i=1,n do
        local q,visible=points[i]:ToScreen()
        local prev=chain[i-1]
        if not q or not visible or q.x~=q.x or q.y~=q.y or math.abs(q.x)>100000 or math.abs(q.y)>100000 then
            chain[i]=false
        else
            if prev and (math.abs(q.x-prev.x)>=ctx.jump or math.abs(q.y-prev.y)>=ctx.jump) then
                chain[i]=false
            else
                chain[i]=q
                if not bottom or q.y>bottom then bottom=q.y end
            end
        end
    end
    chain[n+1]=chain[1]
    if chain[1] and chain[n] and (math.abs(chain[n].x-chain[1].x)>=ctx.jump or math.abs(chain[n].y-chain[1].y)>=ctx.jump) then chain[n]=false end
    for i=#chain,n+2,-1 do chain[i]=nil end
    local s,k=ctx.style,ctx.scale
    local weight=math.max(1,k*ctx.width*(outer and (s==3 and 1 or 1.45) or s==3 and 1.34 or 2.12))
    local colors,source=Combat.zoneInk(ctx,tint)
    if not bottom then return true,nil end
    if not outer and (z.armed or z.spark) then

        if ctx.show then
            if Combat.sparkContour(ctx,chain,source,fraction)==false then return false,bottom end
        end
        return true,bottom
    end
    if not ctx.show then return true,bottom end
    local function draw(path,ink,w) return Combat.visiblePath(ctx,path,ink,w) end
    if not draw(chain,colors.under,weight+math.max(1,1.35*k)) then return false end
    if outer and z.helper and ctx.styled and panel.signals and r>z.r+40 then
        local u=((ctx.time-(panel.pinEnter or ctx.time))*panel.motion*0.68)%1
        local fade=math.sin(math.pi*u)^2
        if fade>0.04 then
            local inner=math.min(0.94,(z.r+18)/r)
            local f=inner+(0.98-inner)*(1-u)
            local center,shown=z.pos:ToScreen()
            if not shown or not center then return true,bottom end
            local cx,cy=center.x,center.y
            local wave={}
            for i=1,n do
                local v=chain[i]
                wave[i]=v and Vec2(cx+(v.x-cx)*f,cy+(v.y-cy)*f) or false
            end
            wave[n+1]=wave[1]
            if ctx.glow>0 then draw(wave,colors.halo[math.floor(22*fade)],k*(1+5*ctx.glow)) end
            draw(wave,colors.pulse[math.floor(19*fade)],math.max(1,k*0.95))
        end
    end
    if s==4 and not outer and chain[1] and chain[n/2+1] then
        local top,bottom=chain[1],chain[n/2+1]
        local cx,cy=(top.x+bottom.x)/2,(top.y+bottom.y)/2
        local ratio=math.max(0.90,1-6*k/math.max(1,math.abs(top.y-bottom.y)/2))
        local inset=ctx.inset or {}
        ctx.inset=inset
        for i=1,n do
            local q=chain[i]
            inset[i]=q and Vec2(cx+(q.x-cx)*ratio,cy+(q.y-cy)*ratio) or false
        end
        inset[n+1]=inset[1]
        for j=#inset,n+2,-1 do inset[j]=nil end
        draw(inset,colors.pulse[15],math.max(1,weight*0.56))
    end

    if not ctx.styled then
        draw(chain,ctx.arc and colors.air[48] or colors.hair[16],weight)
        if ctx.progress then Combat.ray(ctx,chain,n,colors,weight,fraction) end
        return true,bottom
    end
    if ctx.glow>0 and s~=3 and (s==2 or ctx.glass and not outer) then
        if s==2 and not outer and ctx.budget>=n then
            ctx.budget=ctx.budget-n
            draw(chain,colors.bloom[14],weight*(1+6*ctx.glow))
        end
        draw(chain,s==2 and colors.halo[27] or colors.bloom[23],weight*(1+ctx.glow*(s==2 and 2.8 or 1.8)))
    end
    if s==2 or s==3 or outer and s==1 then
        draw(chain,ctx.arc and colors.air[52] or s==3 and colors.hair[32] or s==2 and colors.core[25] or colors.silk[24],weight)
    else
        local unit=Combat.circle[n]
        local part=ctx.part
        if not part then part={} ctx.part=part end
        local first=1
        while first<#chain do
            local last=math.min(first+(s==1 and 5 or 4),#chain)
            local v=unit[math.floor((first+last-1)/2)]
            local light=math.max(0,math.min(1,0.5+0.5*(ctx.ca*v.x+ctx.sa*v.y)))
            local key=math.floor(16.5+16*light)
            for i=first,last do part[i-first+1]=chain[i] end
            for i=#part,last-first+2,-1 do part[i]=nil end
            local ink=colors.silk[key]
            if s==4 then ink=colors[math.floor(32*light)]
            elseif s==5 and ctx.color==1 and tint~=ctx.paint.warn and tint~=ctx.paint.pull and tint~=panel.heroSpark and tint~=panel.cloneSpark then ink=colors.aurora[math.floor(32*light)]
            elseif s==6 then
                local flare=math.abs(2*light-1)^6
                ink=colors.core[math.floor(5+27*flare)]
                if flare>0.1 and ctx.glow>0 then draw(part,colors.halo[math.floor(32*flare)],weight*(1+4*ctx.glow)) end
            end
            draw(part,ctx.arc and colors.air[52] or ink,weight)
            first=last
        end
    end
    if ctx.progress then Combat.ray(ctx,chain,n,colors,weight,fraction) end
    return true,bottom
end
function Combat.zoneArc(ctx,z,r,outer,tint,fraction)
    if r<=0 or not ctx.line and not ctx.poly then return end
    local _,bottom=Combat.connectedArc(ctx,z,r,outer,tint,fraction)
    return bottom
end
do
    local H=Engine.hud
    -- Field Helper · точки @flatixxx
    local points={
    {
        Vector(265.052, -640.024, 0.000),
        Vector(-870.643, 352.229, 0.000),
        Vector(815.293, -187.597, 128.000),
        Vector(-570.747, 884.366, 128.000),
        Vector(-1608.599, 20.511, 128.000),
        Vector(90.150, -1282.911, 128.000),
        Vector(274.904, -3615.162, 256.000),
        Vector(-915.138, 3358.054, 256.000),
    },
    {
        Vector(-309.279, -1312.772, 128.000),
        Vector(255.330, -3210.252, 256.000),
        Vector(-675.390, 2980.949, 256.000),
        Vector(680.384, 188.892, 128.000),
        Vector(-1332.770, -341.179, 128.000),
        Vector(-176.222, 836.785, 128.000),
    },
    {
        Vector(-283.696, -115.490, 0.000),
    },
    {
        Vector(-1081.432, -1046.109, 128.000),
        Vector(582.849, 980.166, 128.000),
    },
}
    local function active()
        if not session.enabled or not m.on() or not m.fieldHelper() or not now
            or not alive(hero.ref) or main.ref~=hero.ref then return end
        local keys=Enum.ButtonCode
        if m.fieldAlt() and not (keys and Input.IsKeyDown and
            (keys.KEY_LALT and Input.IsKeyDown(keys.KEY_LALT) or keys.KEY_RALT and Input.IsKeyDown(keys.KEY_RALT))) then return end
        local limit=m.readNumber(m.fieldLimit,0,120,0)
        if limit>0 then
            local t=GameRules and GameRules.GetDOTATime and GameRules.GetDOTATime(false,false)
            if not t or t>=limit*60 then return end
        end
        local ab=hero.ability_by_name and hero.ability_by_name[W]
        if not validRef(ab) or not A.GetLevel then return end
        local level=A.GetLevel(ab)
        if points[level] and m.fieldLevels[level]() then return points[level],ab end
    end
    local function available()
        return not panel.active and not panel.captured and not captured()
            and not (Input.IsPopupOpen and Input.IsPopupOpen())
            and not (Menu and type(Menu.Opened)=="function" and Menu.Opened())
            and not (GameRules and GameRules.IsPaused and GameRules.IsPaused())
            and not (Player.GetActiveAbility and hero.player_ref and validRef(Player.GetActiveAbility(hero.player_ref)))
    end
    local function readyField(ab)
        if main.pending or now<(main.retry[ab] or -math.huge) or has(hero.ref,"modifier_teleporting") or N.IsChannellingAbility(hero.ref)
            or A.IsInAbilityPhase(ab) or (A.GetCooldown(ab) or 0)>0 then return false end
        local mana=N.GetMana and N.GetMana(hero.ref) or hero.mana or 0
        if A.IsCastable and not A.IsCastable(ab,mana) then return false end
        return A.CanBeExecuted(ab)==-1 and not Combat.inFlight(ab) and rules.can_cast_ability(hero)
    end
    local function open(labels,x,y,w)
        for _,v in ipairs(labels) do
            if x<v.x+v.w+3 and x+w+3>v.x and y<v.y+v.h+3 and y+w+3>v.y then return false end
        end
        return true
    end
    local function projection(point)
        return Vector(point.x,point.y,point.z+10):ToScreen()
    end
    local function hit(pin)
        local pos,visible=projection(pin.point)
        if not visible or not pos then return false end
        local half=pin.w/2
        if math.abs(pos.x-pin.x-half)>3 or math.abs(pos.y-pin.y-half)>3 then return false end
        if Input.GetCursorPos then
            local mx,my=Input.GetCursorPos()
            if mx and my then
                local r=half*2*H.corner()
                local dx=math.max(0,math.abs(mx-pin.x-half)-half+r)
                local dy=math.max(0,math.abs(my-pin.y-half)-half+r)
                return dx*dx+dy*dy<=r*r
            end
        end
        return Input.IsCursorInBounds and Input.IsCursorInBounds(pin.x,pin.y,pin.x+pin.w,pin.y+pin.h)
    end
    function H.collectPins(k,screen,labels)
        panel.fieldHover,panel.fieldPins=nil,nil
        local group,ab=active()
        if not group then return end
        local pins={}
        local wanted=math.max(22,math.floor(34*k*m.readNumber(m.fieldZoom,75,150,100)*0.01+0.5))
        local radius=m.fieldPreview() and m.domes() and fieldSize(ab)
        local input=available()
        local ok=readyField(ab)
        local cd=A.GetCooldown(ab) or 0
        local full=cd>0 and A.GetCooldownLength and A.GetCooldownLength(ab) or 0
        local progress=full>0 and math.max(0,math.min(1,1-cd/full)) or nil
        local reach=A.GetCastRange and A.GetCastRange(ab) or 0
        for _,point in ipairs(group) do
            local p,visible=projection(point)
            if p and visible then
                local size=wanted
                if radius then
                    local v,ok=Vector(point.x,point.y+radius,point.z+10):ToScreen()
                    if v and ok then
                        local extent=math.sqrt((p.x-v.x)^2+(p.y-v.y)^2)
                        size=math.min(size,math.max(20,math.floor(extent*1.24)))
                    end
                end
                local x,y=math.floor(p.x-size/2+0.5),math.floor(p.y-size/2+0.5)
                if x>=4 and y>=4 and x+size<=screen.x-4 and y+size<=screen.y-4 and open(labels,x,y,size) then
                    local pin={x=x,y=y,w=size,h=size,point=point,ab=ab,group=group,at=Data.curtime,
                        ready=ok,progress=progress,far=reach>0 and pos(hero.ref):Distance2D(point)>reach}
                    if input and hit(pin) then panel.fieldHover=pin end
                    pins[#pins+1]=pin
                    labels[#labels+1]=pin
                end
            end
        end
        local hover=panel.fieldHover and panel.fieldHover.point
        if hover~=panel.pinPoint then
            panel.pinPoint,panel.pinEnter=hover,Data.curtime
        end
        panel.fieldPins=pins
    end
    function H.paintPins()
        local s=panel.skin
        for _,pin in ipairs(panel.fieldPins) do
            local hot=pin==panel.fieldHover
            local accent=not pin.ready and colors.dim or pin.far and colors.gold or s and (hot and s.b or s.a) or colors.mint
            local side=pin.w
            local x,y=pin.x,pin.y
            local radius=side*H.corner()
            if panel.alpha<100 then
                H.shadow(Vec2(x,y),Vec2(x+side,y+side),radius,side*0.19,true)
                if panel.tagBlur then H.frost(Vec2(x,y),Vec2(x+side,y+side),radius,true) end
            end
            H.socket(W,x,y,side,accent,pin.progress,hot,not pin.ready)
        end
    end
    function H.pinKey(e)
        if not e or not Enum.ButtonCode or not Enum.EKeyEvent or e.key~=Enum.ButtonCode.KEY_MOUSE1 then return true end
        if e.event==Enum.EKeyEvent.EKeyEvent_KEY_UP then
            local pass=not panel.pinHeld
            panel.pinHeld=nil
            return pass
        end
        if e.event~=Enum.EKeyEvent.EKeyEvent_KEY_DOWN then return true end
        if panel.pinHeld then return false end
        if not panel.fieldPins or #panel.fieldPins==0 or not m.fieldClick() or not available() then return true end
        local group,ab=active()
        if not group then return true end
        for _,pin in ipairs(panel.fieldPins) do
            if pin.group==group and pin.ab==ab and Data.curtime>=pin.at and Data.curtime-pin.at<=0.2 and hit(pin) then
                panel.pinHeld=true
                if busy(main) or not readyField(ab) then return false end
                local s=Data.init_ability(ab)
                if s and s.ref==ab then
                    local r,duration=fieldSize(ab)
                    if pos(hero.ref):Distance2D(pin.point)<=Combat.range(s) then
                        sendField(main,s,pin.point,r,duration,math.max(0,Combat.point(s)))
                    else
                        A.CastPosition(ab,pin.point)
                    end
                end
                return false
            end
        end
        return true
    end
end
function Engine.hud.sparkBadge(b,k)
    local H=Engine.hud
    local x,y,w,h=b.x,b.y,b.w,b.h
    local skin=panel.skin
    local two=b.cd>0
    local rad=math.min(h*0.5,math.max(3,skin and skin.r or 10)*k)
    local accent=b.ramp and b.ramp.smooth[58] or b.ink
    local pad=math.max(4,math.floor(5*k+0.5))
    local side=math.floor((two and 28 or 23)*k+0.5)
    local iy=y+math.floor((h-side)*0.5+0.5)
    local p,q=Vec2(x,y),Vec2(x+w,y+h)
    if panel.alpha<100 then
        H.shadow(p,q,rad,7*k,true)
        local frosted=panel.tagBudget>0 and H.frost(p,q,rad,true)
        if frosted then panel.tagBudget=panel.tagBudget-1 end
        if skin then
            R.filled_rect(p,q,frosted and skin.mist or skin.bg,rad)
            H.bevel(x,y,w/k,h/k,k,rad/k,false)
            if panel.shine then H.reflection(x+rad,y+1,(w-2*rad)/k,14,k,0.27) end
        else
            H.lens(x,y,w,h,rad,k,false)
        end
        H.fill(x+pad,iy,side,side,panel.theme.well,math.min(5*k,rad))
        H.outline(x+pad,iy,x+pad+side,iy+side,math.min(5*k,rad),accent,math.max(1,k*0.75),true)
    end
    H.zoneIcon(F,x+pad+2*k,iy+2*k,side-4*k,math.min(4*k,rad))
    local left,right=x+pad+side+7*k,x+w-8*k
    local cx=math.floor((left+right)*0.5+0.5)
    local function label(str,cy,size,tint)
        local px=math.max(1,math.floor(size*k+0.5))
        local metric=H.textSize(font,px,str)
        if metric and metric.x>right-left then px=math.max(1,math.floor(px*(right-left)/metric.x)) end
        local shadow=H.textShadow(panel.alpha>=40,k)
        -- Whole timer string retains kerning; user color and animation remain available.
        if b.tint~=Combat.zonePaint.warn then
            tint=H.letterTint(tint,true)
            tint=H.animateInk(tint,true,cy<y+h*0.5 and 0.07 or 0.24)
        end
        H.zoneText(str,cx,math.floor(cy+0.5),px,tint,nil,shadow)
    end
    label(b.caption,y+h/2-(two and 7*k or 1.5*k),14,colors.white)
    if two then label("КД "..math.ceil(b.cd).."с",y+h/2+6*k,10,colors.dim) end
    if panel.alpha<100 and right-left>=9*k then
        local f=math.max(0,math.min(1,b.fraction or 0))
        local track=right-left
        local y2=y+h-5*k
        local safeL,safeR=H.safeSpan(w,h,rad,h-5*k,2*k,2*k)
        left,right=math.max(left,x+safeL),math.min(right,x+safeR)
        track=right-left
        if track>0 then
            H.fill(left,y2,track,2*k,panel.theme.chip,k)
            if f>0 then
                H.fill(left,y2,track*f,2*k,accent,math.min(k,track*f/2))
                H.flow(left,y2,track*f/k,2,k,accent,0.44)
            end
        end
    end
end
function Engine.hud.zonePlacement(screen,labels,p,w,h,k,field,bottom,spacing)
    if w+2>screen.x or h+2>screen.y then return end
    local left=math.max(1,math.min(screen.x-w-1,p.x-w/2))
    local top=p.y-h-(field and 17 or 38)*k
    local low=p.y+(field and 44 or 34)*k
    if not field and bottom and bottom>p.y then
        local outside=bottom+spacing
        local upper=p.y-(bottom-p.y)-h-spacing
        if top<upper+spacing*3 and upper>1 then top=upper end
        if low+h+spacing>bottom and outside+h<screen.y-1 then low=outside end
    end
    if field and bottom and low+h+6*k>bottom and bottom+7*k+h+2<screen.y then
        low=math.max(low,bottom+7*k)
    end
    local function fit(x,y,dir,limit)
        if x<1 or x+w>=screen.x then return end
        local start=y
        for i=1,#labels+1 do
            if y<1 or y+h>=screen.y or math.abs(y-start)>limit then return end
            local prior=y
            for _,b in ipairs(labels) do
                if x<b.x+b.w+spacing and b.x<x+w+spacing and y<b.y+b.h+spacing and b.y<y+h+spacing then
                    y=dir==1 and b.y+b.h+spacing+0.1 or b.y-h-spacing-0.1
                end
            end
            if prior==y then return y end
        end
    end
    local y=fit(left,field and low or top,field and 1 or -1,h+spacing+1)
        or fit(left,field and top or low,field and -1 or 1,h+spacing+1)
    if y then return left,y end
    local mid=math.max(1,math.min(p.y-h*0.5,screen.y-h-2))
    local x=p.x+35*k
    y=fit(x,mid,1,h)
    if y then return x,y end
    x=p.x-w-35*k
    y=fit(x,mid,-1,h)
    if y then return x,y end
    y=fit(left,top,-1,3*h) or fit(left,low,1,3*h)
    if y then return left,y end
end
function Combat.drawZones(k,screen,occupied)
    local sparkEdge=m.wraiths()
    local sparkTags=m.sparkLabels()
    local sparks=next(session.sparks) and (sparkEdge or sparkTags)

    local fields=#session.fields>0 and (m.domes() or m.runes())
    local previewAbility
    if m.zones() and Player.GetActiveAbility and hero.player_ref and not panel.active and m.previewZone() and not captured() then
        local ab=Player.GetActiveAbility(hero.player_ref)
        if validRef(ab) then
            local id=itemName(ab)
            if id==W and (m.domes() or m.runes()) or id==F and (sparkEdge or sparkTags) then previewAbility=ab end
        end
    end
    if not (sparks or fields or previewAbility or panel.fieldHover) then return end
    local line=Engine.hud.stroke()
    local skin=panel.skin
    local paint=skin and skin.paint or Combat.zonePaint
    local t=Data.curtime
    local palette=m.sparkPalette()
    if palette and (sparks or previewAbility) then
        panel.heroSpark=Combat.sparkColor(false)
        panel.cloneSpark=Combat.sparkColor(true)
    else panel.heroSpark,panel.cloneSpark=nil,nil end
    local signal=m.sparkSignal()
    local radiusScale=k
    local labels=occupied or {}
    local queued={}
    local cooldowns,claims={},{}
    local master=m.zones()
    local enabled=m.drawRing()
    local styled=master and (enabled==true or type(enabled)=="number" and enabled>0)
    local style=styled and m.readNumber(m.ringStyle,1,6,1) or 3
    local glass=panel.glass
    local phase=styled and t*m.readNumber(m.ringRate,0,200,100)*0.013 or 0
    local ctx={jump=math.max(96,screen.y*0.16),line=line,poly=Render and Render.PolyLine,style=style,budget=440,scale=k,ca=math.cos(phase),sa=math.sin(phase),glass=glass,glow=m.readNumber(m.softRadius,0,100,47)/100}
    if ctx.poly and panel.unsupported and panel.unsupported.PolyLine==ctx.poly then ctx.poly=false end
    ctx.time,ctx.paint,ctx.color=t,paint,m.readNumber(m.radiusColor,1,6,1)
    ctx.sparkPalette=palette

    if ctx.color==6 then ctx.red,ctx.green,ctx.blue=m.radiusInk() end
    ctx.alpha,ctx.width,ctx.show=m.readNumber(m.ringAlpha,10,100,100),m.readNumber(m.lineSize,45,220,90)*0.01,true
    ctx.styled,ctx.lineOn=styled,master and m.ringLine()
    ctx.rate,ctx.length,ctx.pen=m.readNumber(m.arcSpeed,0,200,100)*0.0036,m.readNumber(m.arcLength,4,32,14)*0.01,m.readNumber(m.arcWidth,50,180,105)*0.01
    ctx.phase=ctx.rate*t
    local clockArc,scope,labelsEnabled=m.clockArc(),m.readNumber(m.arcScope,1,3,1),master and m.zoneLabels()

    if sparkEdge then
        local rim=m.readNumber(m.sparkRim,1,6,2)
        local strength=m.readNumber(m.sparkOpacity,15,100,90)*0.01
        local rate=m.readNumber(m.sparkRate,10,200,60)
        ctx.sparkMotion=m.sparkMotion() and rim or false
        ctx.sparkPhaseFX=m.sparkPhaseFX() and ctx.sparkMotion and rim>1
        ctx.sparkPhase=t*rate*0.006
        ctx.sparkWave=m.readNumber(m.sparkWave,5,40,19)*0.01
        if ctx.sparkMotion==3 then strength=strength*(0.86+0.14*math.cos(t*rate*0.04)) end
        ctx.sparkLevel=math.max(1,math.min(64,math.floor(64*strength+0.5)))
        ctx.sparkWidth=m.readNumber(m.sparkWidth,50,200,100)*0.01
        ctx.sparkGlow=rim==1 and 0 or m.readNumber(m.sparkGlow,0,100,45)*0.01
    end
    local sparkTotal=0
    if sparks then
        if session.orderedSparks then sparkTotal=#session.orderedSparks
        else for _ in pairs(session.sparks) do sparkTotal=sparkTotal+1 end end
    end
    ctx.sparkHaloTier=sparkTotal>=22 and 0 or 1
    -- Bounded per-frame animation work when a large number of Wraiths is placed.
    ctx.sparkFXBudget=sparkTotal>=22 and 0 or 12
    local function arc(z,r,outer,tint,fraction)
        ctx.show=not (z.armed or z.spark) or sparkEdge
        if not ctx.show then return end
        local spark=z.armed or z.spark
        ctx.spark=not not spark
        if spark then
            ctx.sparkOffset=(z.pos.x*0.00091+z.pos.y*0.00137)%1
            ctx.sparkZoneLevel=ctx.sparkLevel
            if ctx.sparkPhaseFX then
                local power=1
                local armed=z.armed
                if armed and t<armed then power=0.76+0.24*math.max(0,math.min(1,fraction or 0))
                elseif armed and t-armed<0.44 then power=1+0.10*math.exp(-9*math.max(0,t-armed))
                elseif z.ends and z.ends-t<2 then
                    power=0.90+0.10*math.cos((z.ends-t)*math.pi*2)
                end
                ctx.sparkZoneLevel=math.max(1,math.min(64,math.floor(ctx.sparkLevel*power+0.5)))
            end
        else ctx.sparkZoneLevel=nil end
        ctx.arc=clockArc and not outer and z.ends~=nil and (spark and scope~=2 or not spark and scope~=3)
        ctx.progress=ctx.arc or (not spark and ctx.lineOn and z.ends~=nil)
        ctx.scale=radiusScale
        return Combat.zoneArc(ctx,z,r,outer,tint,clockArc and fraction or 1)
    end
    local function badge(p,z,caption,tint,id,fraction,bottom)
        ctx.spark=id==F
        local _,labelsRamp=Combat.zoneInk(ctx,tint)
        local row={center=p,z=z,caption=caption,tint=tint,ink=labelsRamp.core[20],ramp=labelsRamp,id=id,fraction=fraction,bottom=bottom}
        queued[#queued+1]=row
        if id==F then
            labels[#labels+1]={x=p.x-24*k,y=p.y-36*k,w=48*k,h=53*k}
        end
        return row
    end
    local function layout(b)
        local p,z,caption,tint,id,fraction,bottom=b.center,b.z,b.caption,b.tint,b.id,b.fraction,b.bottom
        local cd=0
        local sources
        if not z.preview and (id==W and m.zoneCD() or id==F and m.sparkCD()) then
            sources=b.abilities or (z.ab and {[z.ab]=z.caster})
            if sources then
                local nearest=math.huge
                for ab,caster in pairs(sources) do
                    if not claims[ab] and validRef(ab) and (caster==hero.ref or alive(caster)) then
                        if cooldowns[ab]==nil then cooldowns[ab]=A.GetCooldown(ab) or 0 end
                        if cooldowns[ab]>0 then nearest=math.min(nearest,cooldowns[ab]) end
                    end
                end
                if nearest<math.huge then cd=nearest end
            end
        end
        local compact=style==3
        local wide=z.preview or caption:find("Рун",1,true) or caption:find("Активен",1,true)
        local h=(compact and 19 or style==1 and (cd>0 and 34 or 26) or cd>0 and 33 or 21)*k
        local w=(compact and ((wide and 80 or 61)+(cd>0 and 46 or 0)) or style==1 and (wide and 92 or 80) or 80)*k
        if skin then
            w=(wide and 124 or caption:find("До",1,true) and 110 or cd>0 and 96 or 86)*k
            h=(cd>0 and 44 or 36)*k
        end
        if id==F then
            h=(cd>0 and 41 or 33)*k
            w=(wide and 124 or cd>0 and 102 or 91)*k
        end
        if z.preview then w=math.max(w,(skin and 150 or 124)*k) end
        if caption:find("×",1,true) then w=w+30*k end
        if id==F then
            local d=Engine.hud.textSize(font,math.max(1,math.floor(14*k+0.5)),caption)
            w=math.max(w,math.min(205*k,(d and d.x or 0)+54*k))
        end
        if skin then w,h=math.ceil(w),math.ceil(h) end
        local spacing=math.max(4,(skin and 6 or compact and 4 or 5)*k)
        local x,y=Engine.hud.zonePlacement(screen,labels,p,w,h,k,id==W,bottom,spacing)
        if not x then return end
        if cd>0 and sources then
            for ab,caster in pairs(sources) do
                if cooldowns[ab] and cooldowns[ab]>0 then claims[ab]=true end
            end
        end
        b.x,b.y,b.w,b.h,b.cd=math.floor(x+0.5),math.floor(y+0.5),w,h,cd
        labels[#labels+1]=b
    end
    local function drawBadge(b)
        if b.id==F then return Engine.hud.sparkBadge(b,k) end
        if skin then return Engine.hud.zoneLabel(b,k) end
        local x,y,h,w=b.x,b.y,b.h,b.w
        local caption,tint,id,fraction,cd=b.caption,b.tint,b.id,b.fraction,b.cd
        local ramp=b.ramp or Combat.ramps[tint]
        local primaryWave,secondaryWave=0.07,0.24
        local r=math.min(h*0.5,(style==3 and 9 or style==1 and 12 or 10)*k)
        local p0,q0=Vec2(x,y),Vec2(x+w-(style==3 and cd>0 and 46*k or 0),y+h)
        Engine.hud.shadow(p0,q0,r,7*k,true)
        if panel.tagBudget>0 and Engine.hud.frost(p0,q0,r,true) then panel.tagBudget=panel.tagBudget-1 end
        if tint==paint.warn or id==F and tint==paint.pull then primaryWave,secondaryWave=nil,nil end
        if style==1 then
            Engine.hud.lens(x,y,w,h,12*k,k,false)
            local cy=y+h*0.5-k
            R.filled_rect(Vec2(x+4*k,cy-10*k),Vec2(x+24*k,cy+10*k),ramp.dim,5*k)
            Engine.hud.zoneIcon(id,x+5*k,cy-9*k,18*k,4*k)
            local cx=x+(w+21*k)/2
            Engine.hud.zoneText(caption,cx,cy-(cd>0 and 5*k or 0),12*k,ramp[15],primaryWave)
            if cd>0 then Engine.hud.zoneText("КД "..math.ceil(cd).."с",cx,cy+6*k,9*k,colors.dim,secondaryWave) end
            local track=w-16*k
            local edge=track*fraction
            R.filled_rect(Vec2(x+8*k,y+h-3*k),Vec2(x+w-8*k,y+h-k),paint.cool,k)
            Combat.gradient(x+8*k,y+h-3*k,edge,2*k,ramp[32],ramp[0],k)
            return
        elseif style==3 then
            local cut=x+w-(cd>0 and 46*k or 0)
            Engine.hud.lens(x,y,cut-x,h,9*k,k,false)
            Engine.hud.zoneIcon(id,x+3*k,y+3*k,13*k,6*k)
            Engine.hud.zoneText(caption,(x+cut+14*k)/2,y+h/2,10*k,ramp.hair[32],primaryWave)
            if cd>0 then
                Engine.hud.lens(cut+2*k,y,x+w-cut-2*k,h,9*k,k,false)
                Engine.hud.zoneText("КД "..math.ceil(cd).."с",cut+24*k,y+h/2,9*k,colors.white,secondaryWave)
            end
            return
        end
        Engine.hud.lens(x,y,w,h,10*k,k,false)
        local track=w-20*k
        R.filled_rect(Vec2(x+10*k,y+h-4*k),Vec2(x+w-10*k,y+h-2*k),ramp.dim,k)
        if fraction>0 then
            R.filled_rect(Vec2(x+10*k,y+h-4*k),Vec2(x+10*k+track*math.max(0,math.min(1,fraction)),y+h-2*k),tint,k)
        end
        Engine.hud.zoneIcon(id,x+3*k,y+(h-16*k)/2,16*k,3*k)
        Engine.hud.zoneText(caption,x+w/2+9*k,y+10*k,11*k,ramp.core[20],primaryWave)
        if cd>0 then
            Engine.hud.zoneText("КД "..math.ceil(cd).."с",x+w/2+9*k,y+23*k,10*k,colors.dim,secondaryWave)
        end
    end
    local groups=sparks and sparkTags and {}
    local mergeNearby=groups and m.stackZones()
    local outlines=sparks and sparkEdge and {}
    local function sameRing(a,b)
        return a.r==b.r and a.pos:Distance2D(b.pos)<=8 and math.abs(a.pos.z-b.pos.z)<6
    end

    local function zone(z,id,preview)
        local spark=id==F
        local center,shown=z.pos:ToScreen()
        local pull=not spark and Combat.drawPull(z) or 0
        if not shown and center then
            local pad=math.max(z.r,pull)*math.max(1.6,screen.y/480)
            if center.x < -pad or center.x>screen.x+pad or center.y < -pad or center.y>screen.y+pad then return end
        end
        local left=z.ends and z.ends-t
        if left and left<=0 then return end
        local charging=not not (z.armed and z.armed>t)
        local began=spark and z.armed or z.start or z.sent or t
        local fraction=left and math.max(0,math.min(1,left/math.max(0.01,z.ends-began))) or 1
        local tint=spark and (z.caster==hero.ref and paint.spark or paint.double) or (z.caster==hero.ref and paint.field or paint.echo)
        if spark then
            if z.caster==hero.ref then tint=panel.heroSpark or tint
            else tint=panel.cloneSpark or tint end
        end
        if charging then
            if signal then tint=paint.pull end
            fraction=math.max(0,(t-z.start)/math.max(0.01,z.armed-z.start))
        elseif left and left<=2 and (not spark or signal) then tint=paint.warn end
        local bottom
        if not spark and m.runes() and pull>0 and (not m.domes() or math.abs(pull-z.r)>1) then bottom=arc(z,pull,true,paint.pull,fraction) end
        if spark and outlines and not preview then
            local duplicate
            for _,other in ipairs(outlines) do
                if sameRing(z,other.z) then
                    duplicate=other
                    break
                end
            end
            local at=charging and z.armed or z.ends or math.huge
            if not duplicate then
                outlines[#outlines+1]={z=z,tint=tint,fraction=fraction,at=at}
            elseif at<duplicate.at then
                duplicate.z,duplicate.tint,duplicate.fraction,duplicate.at=z,tint,fraction,at
            end
        elseif spark and (sparkEdge) or not spark and m.domes() then bottom=arc(z,z.r,false,tint,fraction) end
        if not shown or not center or (spark and not sparkTags) or (not spark and not labelsEnabled) then return end

        local caption
        if preview then
            if not spark and m.runes() and pull>0 then
                local corrected=math.abs(pull-z.pull)>0.5 and "~" or ""
                caption=(m.domes() and math.floor(z.r).." / " or "Руны ")..corrected..math.floor(pull+0.5)
            else caption=(spark and "Спарк " or "Поле ")..math.floor(z.r) end
        elseif charging then caption=string.format("До %.1f",math.max(1,math.ceil((z.armed-t)*10-0.000001))/10)
        elseif left then caption=left<5 and string.format("%.1fс",math.ceil(left*10-0.000001)/10) or math.ceil(left).."с"
        else caption="Активен" end
        if spark and groups and not preview then
            local at=charging and z.armed or z.ends or math.huge
            local pick
            for _,g in ipairs(groups) do
                -- Keep distinct radii independent if nearby grouping is disabled.
                if sameRing(g.anchor,z) or mergeNearby and g.anchor.pos:Distance2D(z.pos)<135
                    and math.abs(g.anchor.pos.z-z.pos.z)<72 then
                    pick=g
                    break
                end
            end
            local entry={center=center,z=z,caption=caption,tint=tint,fraction=fraction,at=at}
            if not pick then
                pick={anchor=z,n=0,charging=0,abilities={}}
                groups[#groups+1]=pick
            end
            pick.n=pick.n+1
            if charging then pick.charging=pick.charging+1 end
            if z.ab then pick.abilities[z.ab]=z.caster end
            local slot=charging and "arming" or "active"
            if not pick[slot] or at<pick[slot].at then pick[slot]=entry end
        else badge(center,z,caption,tint,id,fraction,bottom) end
    end
    if sparks then
        if not session.orderedSparks then
            local sparks={}
            for _,z in pairs(session.sparks) do sparks[#sparks+1]=z end
            if #sparks>1 then
                table.sort(sparks,function(a,b)
                    if a.start~=b.start then return a.start>b.start end
                    if a.pos.x~=b.pos.x then return a.pos.x<b.pos.x end
                    if a.pos.y~=b.pos.y then return a.pos.y<b.pos.y end
                    if a.pos.z~=b.pos.z then return a.pos.z<b.pos.z end
                    return (a.ends or math.huge)<(b.ends or math.huge)
                end)
            end
            session.orderedSparks=sparks
        end
        for _,z in ipairs(session.orderedSparks) do zone(z,F) end
        local edge={}
        if outlines then
            for _,o in ipairs(outlines) do edge[o.z]=arc(o.z,o.z.r,false,o.tint,o.fraction) end
        end
        if groups then
            for _,g in ipairs(groups) do
                local entry=g.active or g.arming
                local count=g.active and g.n-g.charging or g.n
                local prefix=count>1 and ("×"..count.." ") or ""
                local suffix=g.active and g.charging>0 and (" +"..g.charging) or ""
                local row=badge(entry.center,entry.z,prefix..entry.caption..suffix,entry.tint,F,entry.fraction,edge[entry.z])
                row.abilities=g.abilities
            end
        end
    end
    if fields then
        for _,z in ipairs(session.fields) do if not z.pending then zone(z,W) end end
    end
    local function previewAt(point,ab,id,caster)
        local z=panel.preview
        if not z or z.ab~=ab or z.pos.x~=point.x or z.pos.y~=point.y or z.pos.z~=point.z then
            z={pos=Combat.snapshot(point),ab=ab,preview=true}
            panel.preview=z
        end
        z.r=id==W and fieldSize(ab) or Combat.sparkRadius(ab)
        z.pull=id==W and Combat.pullRadius(ab) or 0
        z.caster,z.helper,z.spark=caster,nil,id==F
        return z
    end
    local function cursorZone()
        local pin=panel.fieldHover
        if pin and m.fieldPreview() and validRef(pin.ab) then
            local p=previewAt(pin.point,pin.ab,W,hero.ref)
            local radius=p.r
            p.helper=pin.ready and m.domes()
            if m.domes() then arc(p,p.r,false,paint.field,1) end
            local pull=Combat.drawPull(p)
            if m.runes() and pull>0 and (not m.domes() or math.abs(pull-radius)>1) then arc(p,pull,true,paint.pull,1) end
            return
        end
        local ab=previewAbility
        if not ab or not Input.GetWorldCursorPos then return end
        local id=itemName(ab)
        local p=Input.GetWorldCursorPos()
        if not p then return end
        local caster=copy.ability_by_name and copy.ability_by_name[id]==ab and clone.ref or hero.ref
        zone(previewAt(p,ab,id,caster),id,true)
    end
    cursorZone()
    k=k*m.readNumber(m.zoneZoom,75,155,100)*0.01
    if #queued>1 then
        table.sort(queued,function(a,b)
            local ta=a.z.armed and a.z.armed>t and a.z.armed or a.z.ends or math.huge
            local tb=b.z.armed and b.z.armed>t and b.z.armed or b.z.ends or math.huge
            if ta~=tb then return ta<tb end
            if a.center.y~=b.center.y then return a.center.y<b.center.y end
            return a.center.x<b.center.x
        end)
    end
    local firstBadge=#labels+1
    for _,b in ipairs(queued) do layout(b) end
    for i=firstBadge,#labels do drawBadge(labels[i]) end
end
function Engine.hud.progress(u,id,left)
    if not m.timeline() or not N.GetModifier or not Modifier then return end
    local mod=N.GetModifier(u,id)
    if not mod then return end
    local born=Modifier.GetCreationTime and Modifier.GetCreationTime(mod)
    local ends=Modifier.GetDieTime and Modifier.GetDieTime(mod)
    if type(born)=="number" and type(ends)=="number" and ends>born and ends-born<60 then
        return math.min(1,left/(ends-born))
    end
    return math.min(1,left/3)
end
function Engine.hud.counterpart(id,inventory,index)
    if not id then return end
    if not inventory then return hero.ability_by_name and hero.ability_by_name[id] end
    if panel.otherSession~=session or panel.otherAt~=now or panel.otherHero~=hero.ref then
        panel.otherSession,panel.otherAt,panel.otherHero=session,now,hero.ref
        panel.otherSlots={}
        for i=0,5 do
            local ab=slotItem(hero.ref,i)
            if validRef(ab) then
                local name=itemName(ab)
                if name then
                    local matches=panel.otherSlots[name] or {}
                    matches[#matches+1]=ab
                    panel.otherSlots[name]=matches
                end
            end
        end
    end
    local matches=panel.otherSlots[id]
    if not matches then return end
    local ordinal=1
    for slot=0,index-1 do
        local prev=panel.slots[slot]
        if validRef(prev) and itemName(prev)==id then ordinal=ordinal+1 end
    end
    return matches[ordinal]
end
function Engine.hud.state(ab)
    if not validRef(ab) or A.GetLevel and A.GetLevel(ab)==0 and not (itemName(ab) or ""):match("^item_") then
        return "–",colors.dim
    end
    local cd=A.GetCooldown(ab) or 0
    if cd>0 then
        local clock=cd<1 and m.finishCD() and string.format("%.1f",math.ceil(cd*10-0.000001)/10) or tostring(math.ceil(cd))
        return clock,cd<1 and colors.mint or colors.gold
    end
    if (A.GetManaCost(ab) or 0)>(hero.mana or 0) then return "–",colors.blue end
    if A.CanBeExecuted(ab)~=-1 then return "–",colors.dim end
    return "Гот.",colors.mint
end
function Engine.hud.control(u)
    if not m.statusStrip() then return end
    if reflect(u) then return "Blade Mail",colors.red end
    local id,title
    local w=Engine.duo.window(u)
    if w then id,title=w.id,w.name
    elseif has(u,"modifier_sheepstick_debuff") then
        id,title="modifier_sheepstick_debuff","Hex"
        if has(u,SILENCE) and m.timeline() then
            local hex,bt=Combat.remaining(u,id),Combat.remaining(u,SILENCE)
            if hex>0 and hex<60 and bt>0 and bt<60 then
                return "Hex + BT",colors.mint,Engine.hud.progress(u,id,hex) or 0,Engine.hud.progress(u,SILENCE,bt) or 0,hex,bt
            end
        end
    elseif has(u,SILENCE) then id,title=SILENCE,"BT"
    elseif has(u,"modifier_rod_of_atos_debuff") then id,title="modifier_rod_of_atos_debuff","Atos"
    elseif has(u,"modifier_item_aeon_disk_buff") then id,title="modifier_item_aeon_disk_buff","Aeon"
    elseif has(u,"modifier_black_king_bar_immune") then id,title="modifier_black_king_bar_immune","BKB"
    elseif has(u,"modifier_item_black_king_bar_immune") then id,title="modifier_item_black_king_bar_immune","BKB" end
    if not id then return end
    local left=Combat.remaining(u,id)
    if left>0 and left<60 then
        return string.format("%s %.1f",title,math.ceil(left*10-0.000001)/10),left<=0.55 and colors.gold or colors.mint,Engine.hud.progress(u,id,left)
    end
    return title,colors.blue
end
function Engine.hud.count()
    if not m.imageCount() then return 0 end
    local count=0
    for u,i in pairs(session.images) do
        if not i.manual and i.owner==clone.ref and alive(u) then count=count+1 end
    end
    return count
end
function Engine.hud.reserveBars(k,screen,occupied)
    if not N.GetHealthBarOffset then return end
    local function reserve(u)
        if not seen(u) then return end
        local p,on=(pos(u)+Vector(0,0,N.GetHealthBarOffset(u) or 0)):ToScreen()
        if on and p then
            occupied[#occupied+1]={x=p.x-68*k,y=p.y-15*k,w=136*k,h=34*k}
        end
    end
    reserve(hero.ref)
    reserve(clone.ref)
    reserve(clone.target)
    if main.target~=clone.target then reserve(main.target) end
end
function Engine.hud.zones(k,screen,occupied)
    local helper=m.fieldHelper()
    if helper or m.zones() and m.zoneLabels() and #session.fields>0 or m.sparkLabels() and next(session.sparks) then
        Engine.hud.reserveBars(k,screen,occupied)
    end
    if helper then Engine.hud.collectPins(k,screen,occupied) end
    Combat.drawZones(k,screen,occupied)
    if panel.fieldPins then Engine.hud.paintPins(k,screen,occupied) end
end
function Engine.hud.draw()
    if type(Data.curtime)~="number" or Data.curtime~=Data.curtime then return end
    local live=clone.mode~=nil and alive(clone.ref)
    local marker=m.comboBadge() and session.enabled and m.on() and not captured() and session.marker
    local show=Engine.hud.panelVisible(live)
    if not show then
        if panel.active then Engine.hud.savePanel() end
        panel.w,panel.session,panel.captured,panel.down,panel.extra=nil,nil,nil,nil,nil
    end
    panel.fieldHover,panel.fieldPins=nil,nil
    if not show and not (session.enabled and m.on() and R) then return end
    local zones=m.zones() or m.wraiths() or m.sparkLabels() or m.domes() or m.runes() or m.fieldHelper()
    if not show and not marker and not (live and m.hud()) and not zones and not m.debug() then return end
    if not (R.filled_rect and (R.font and R.text or Render and Render.LoadFont and Render.Text)) then return end
    if not Engine.hud.selectFont() then return end
    local screen=R.screen_size
    if not screen or not screen.x or not screen.y or screen.x<64 or screen.y<64 then return end
    local nativeGradient=Render and Render.Gradient
    if panel.nativeGradient~=nativeGradient or panel.wrapperGradient~=R.gradient then
        panel.nativeGradient,panel.wrapperGradient=nativeGradient,R.gradient
        panel.gradient,panel.flat=nativeGradient or R.gradient,nil
    end
    Engine.hud.panelTheme()
    Engine.hud.selectSkin()
    local worldScale=math.min((screen.x-8)/236,(screen.y-10)/132,math.max(1,screen.y/1080)*m.readNumber(m.scale,75,150,100)/100)
    local hudScale=math.min((screen.x-4)/264,(screen.y-4)/184,math.max(1,screen.y/1080)*m.readNumber(m.panelSize,65,180,100)/100)
    local badgeScale=math.min((screen.x-8)/236,(screen.y-10)/60,worldScale*m.readNumber(m.badgeZoom,75,155,100)*0.01)
    local k=worldScale
    local occupied={}
    local function occupy(x,y,w,h)
        local box={x=x,y=y,w=w*k,h=h*k}
        occupied[#occupied+1]=box
        return box
    end
    local function place(cx,top,w,h)
        local ww,hh=w*k,h*k
        local x=math.max(3,math.min(screen.x-ww-3,cx-ww/2))
        local y=math.max(3,math.min(screen.y-hh-4,top))
        local gap=5*k
        local function free(left,top)
            if left<3 or top<3 or left+ww>screen.x-3 or top+hh>screen.y-4 then return false end
            for _,b in ipairs(occupied) do
                if left+ww+gap>b.x and b.x+b.w+gap>left and top+hh+gap>b.y and b.y+b.h+gap>top then return false end
            end
            return true
        end
        if free(x,y) then return occupy(x,y,w,h) end
        local best,bx,by=math.huge,x,y
        local function try(left,top)
            local d=(left-x)^2*1.35+(top-y)^2
            if d<best and free(left,top) then best,bx,by=d,left,top end
        end
        for _,b in ipairs(occupied) do
            local l,r=b.x-ww-gap,b.x+b.w+gap
            local t,d=b.y-hh-gap,b.y+b.h+gap
            try(x,t) try(x,d) try(l,y) try(r,y)
            try(l,t) try(r,t) try(l,d) try(r,d)
        end
        if best==math.huge then
            for _,l in ipairs({3,math.max(3,screen.x-ww-3),x}) do
                for _,t in ipairs({3,math.max(3,screen.y-hh-4),y}) do try(l,t) end
            end
        end
        if best<math.huge then return occupy(bx,by,w,h) end
    end
    local target=live and not Combat.helping(clone) and clone.target or nil
    if not safeTarget(target) then target=nil end
    local sz=Engine.hud.size
    local hPanel=target and sz.battle or sz.h
    local px,py,hover,extra
    if show then
        k=hudScale
        px,py,hover=Engine.hud.panelPosition(screen,k)
        px,py=math.floor(px+0.5),math.floor(py+0.5)
        Engine.hud.light(px,py,k)
        occupy(px,py,sz.w,hPanel)
        local comparison=m.readNumber(m.compare,1,4,2)
        local oldExtra=panel.extra
        panel.extra=nil
        if live and alive(hero.ref) and comparison~=1 then
            local over=hover
            if comparison==2 and Input.GetCursorPos then
                local mx,my=panel.mx,panel.my
                local top=py+math.min(0,oldExtra or 0)*k
                local bottom=py+math.max(hPanel,oldExtra and oldExtra+sz.other or 0)*k
                over=mx and my and mx>=px and mx<=px+sz.w*k and my>=top and my<=bottom
            end
            if comparison==4 or comparison==3 and target or comparison==2 and over and not panel.active then
                local need=sz.other+sz.gap
                if py+(hPanel+need+5)*k<=screen.y-2 then extra=hPanel+sz.gap
                elseif py>=need*k+2 then extra=-need end
                if extra then panel.extra=extra occupy(px,py+extra*k,sz.w,sz.other) end
            end
        end
    end
    k=worldScale
    local dev=session.telemetry
    if dev then
        local debugBox=place(126.5*k,screen.y*0.34,225,146)
        if debugBox then
        local x,y=debugBox.x,debugBox.y
        local title=dev.clock and string.format("%s  Герой %.2f  Клон %.2f мс",session.rage and "Rage" or "Обычный",dev.main,dev.double) or "История действий"
        Engine.hud.lens(x,y,225*k,146*k,15*k,k,true)
        local heading=panel.faceFallback and ("Шрифт: "..(panel.faceName or "Dota 2")) or title
        local measure=Engine.hud.textSize and Engine.hud.textSize(font,12*k,heading)
        local headerPx=measure and 12*k*math.min(1,210*k/math.max(1,measure.x)) or 12*k
        Engine.hud.drawText(font,headerPx,Vec2(x+112*k,y+12*k),heading,panel.faceFallback and colors.gold or colors.mint,{true,true})
        Engine.hud.drawText(font,11*k,Vec2(x+112*k,y+29*k),"Повторы предметов  "..dev.retries,colors.gold,{true,true})
        local blur=panel.blur==0 and "выкл" or (panel.alpha<=0 or panel.alpha>=100) and "скрыт"
            or (not Render or not Render.Blur or panel.blurRetry and Data.curtime<panel.blurRetry) and "нет API" or "вкл"
        local shadow=panel.shadowStrength<=0 and "выкл" or (not Render or not Render.Shadow
            or panel.unsupported and panel.unsupported.Shadow==Render.Shadow) and "резерв" or "вкл"
        local material="Блюр "..blur.."    Тени "..shadow
        local size=Engine.hud.textSize(font,11*k,material)
        Engine.hud.drawText(font,11*k*math.min(1,210*k/math.max(1,size and size.x or 210*k)),Vec2(x+112*k,y+46*k),material,colors.white,{true,true})
        for i,event in ipairs(dev.history) do
            local str=string.format("%.1f  %s",now-event.at,event.text)
            local measured=Engine.hud.textSize and Engine.hud.textSize(font,11*k,str)
            local length=measured and measured.x or #str*5*k
            Engine.hud.drawText(font,11*k*math.min(1,212*k/math.max(1,length)),Vec2(x+112*k,y+(47+i*17)*k),str,colors.white,{true,true})
        end
        end
    end
    if not show and not (live and m.hud()) and not marker then
        if zones then Engine.hud.zones(k,screen,occupied) end
        return
    end
    local function rect(x,y,w,h,tint,r)
        if w<=0 or h<=0 then return end
        Engine.hud.fill(x,y,w*k,h*k,tint,(r or 0)*k)
    end
    local function text(x,y,str,col,size,f,wave,whole)
        local px,py=math.floor(x+0.5),math.floor(y+0.5)
        local shadow=Engine.hud.textShadow(panel.alpha>=50 or panel.skin and panel.skin.free,k)
        if not f and (panel.typeColor or panel.textPhase) and not str:find("%%") and not str:find(" ед.",1,true) then
            local timer=str:match("^%d+%.?%d*$") or str:match("^%d+%.?%d*с$") or str:find("КД ",1,true)
                or str:find("≈",1,true) or str:sub(1,1)=="~" or str:match("^ТП %d")
            if wave or timer or str:find("[\208\209]") then
                col=Engine.hud.letterTint(col,timer)
                if not whole and Engine.hud.letters(str,px,py,math.max(1,math.floor(size*k+0.5)),col,timer,wave,shadow) then return end
                col=Engine.hud.animateInk(col,timer,wave)
            end
        end

        local pixels=math.max(1,math.floor(size*k+0.5))
        Engine.hud.drawLetterShadow(f or font,pixels,px,py,str,shadow)
        Engine.hud.drawText(f or font,pixels,Vec2(px,py),str,col,{true,true})
    end
    if not panel.widths or panel.scale~=worldScale or panel.hudSize~=hudScale or panel.badgeSize~=badgeScale or panel.measure~=Engine.hud.textSize or panel.widthCount>=256 then
        panel.widths,panel.widthCount,panel.scale,panel.hudSize,panel.measure,panel.badgeSize={},0,worldScale,hudScale,Engine.hud.textSize,badgeScale
    end
    local function width(s,size)
        local key=k==worldScale and size or k==hudScale and -size or size+1024
        local widths=panel.widths[key]
        if not widths then widths={} panel.widths[key]=widths end
        if widths[s] then return widths[s] end
        panel.widthCount=panel.widthCount+1
        local measured=Engine.hud.textSize and Engine.hud.textSize(font,math.max(1,math.floor(size*k+0.5)),s)
        local length=measured and measured.x
        widths[s]=type(length)=="number" and length>0 and length<math.huge and length/k
            or math.max(1,select(2,s:gsub("[^\128-\191]",""))*size*0.59)
        return widths[s]
    end
    local function fitName(name,limit,size)
        if width(name,size)<=limit then return name end
        local cut=""
        for c in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            if width(cut..c.."…",size)>limit then break end
            cut=cut..c
        end
        return cut.."…"
    end
    local function card(x,y,w,h)
        local rad=(panel.skin and math.max(1,panel.skin.r) or 10.5)*k
        local p,q=Vec2(x,y),Vec2(x+w*k,y+h*k)
        Engine.hud.shadow(p,q,rad,8*k,true)
        if panel.tagBlur then Engine.hud.frost(p,q,rad,true) end
        if panel.skin then Engine.hud.pen(x,y,k).frame(w,h,panel.skin.a,true)
        else Engine.hud.lens(x,y,w*k,h*k,10.5*k,k,false) end
    end
    local function image(name,x,y,w,h,dim,radius,noLabel)
        if Engine.hud.paintIcon(name,x,y,w*k,h*k,dim and colors.dim or colors.white,(radius or 5)*k) then return end
        rect(x,y,w,h,colors.slot,radius or 5)
        local code=Engine.hud.short[name] or (name and name:match("/([%w]+)[%w_]*_png%.vtex_c$"))
        code=code and code:sub(1,2):upper() or "·"
        if not noLabel then text(x+w*k/2,y+h*k/2,code,colors.white,math.min(11,h*0.54)) end
        return code
    end
    local function lifeBar(x,y,w,progress,tint,urgent)
        rect(x,y,w,2,colors.slot,1)
        if progress<=0 then return end
        local length=w*k*progress
        local left=urgent and colors.gold or colors.mint
        Combat.gradient(x,y,length,2*k,left,tint,k)
        if length>4*k then rect(x+length-2*k,y,2,2,colors.white,1) end
    end
    local ribbonDraw
    local history=session.ribbon
    if history and not m.ribbon() then session.ribbon=nil
    elseif history and show then
        k=hudScale
        while history[1] and (now-history[1].at>=5 or now<history[1].at) do table.remove(history,1) end
        local total,hh=#history,36
        local bottom=py+(hPanel+(extra and extra>0 and (sz.gap+sz.other) or 0))*k
        if total>0 then
            local w=total*64+4
            local ribbonBox=place(px+sz.w*0.5*k,bottom+sz.gap*k,w,hh)
            if ribbonBox then ribbonDraw={x=ribbonBox.x,y=ribbonBox.y,w=w,h=hh} end
        end
    end
    k=worldScale
    local lockCard
    if marker then
        local u=marker.u
        local visible,p
        if u and safeTarget(u) then
            local offset=N.GetHealthBarOffset and N.GetHealthBarOffset(u) or 0
            p,visible=(pos(u)+Vector(0,0,offset)):ToScreen()
        end
        local title=marker.lock and (m.readNumber(m.selection,1,6,1)==6 and "ФИКС" or "ФОКУС") or "КОМБО"
        local tint=colors.mint
        if marker.state=="search" then title,tint="ПОИСК",colors.gold
        elseif marker.state=="miss" then title,tint="НЕТ ЦЕЛИ",colors.gold
        elseif marker.state=="fog" or not p then title,tint="НЕТ ОБЗОРА",colors.gold
        elseif reflect(u) then title,tint="BLADE MAIL",colors.red
        elseif not visible then title=title.." • ВНЕ ЭКРАНА" end
        if marker.solo then title=title.." • КЛОН" end
        local actor=marker.solo and clone or main
        if actor.target~=u and clone.target==u then actor=clone end
        local pending=actor.pending
        local id=pending and validRef(pending.ref) and itemName(pending.ref)
        local stage,step="Атака",6
        if id==D then stage,step="Призыв",1
        elseif id==W then stage,step="Поле",3
        elseif id==Q then stage,step="Flux",4
        elseif id==F then stage,step="Spark",5
        elseif id and (controlItems[id] or id==THORN or id=="item_orchid" or pending.link) then stage,step="Контроль",2
        elseif pending then stage,step="Предмет",2
        elseif actor.action=="Сближение" or actor.action=="Погоня" or actor.longChase then stage,step="Сближение",0
        elseif actor.action and actor.action~="Атака" and actor.action~="Готов" then stage,step=actor.action,0 end
        if marker.state~="target" or not visible then stage,step="Ожидание",0 end
        local subtitle=(session.rage and "RAGE" or "ОБЫЧНЫЙ").." · "..stage
        k=badgeScale
        local w=math.min(252,math.max(140,math.ceil(width(title,13))+51,math.ceil(width(subtitle,10))+51))
        local unitId=u and safeTarget(u) and N.GetUnitName(u)
        local icon=type(unitId)=="string" and unitId:match("^npc_dota_hero_") and ("panorama/images/heroes/icons/"..unitId.."_png.vtex_c") or nil
        local label=fitName(subtitle,w-51,10)
        k=worldScale
        local stageTint=step==1 and colors.purple or step==2 and colors.gold or step==3 and colors.blue
            or step==4 and colors.purple or step==5 and colors.blue or tint
        lockCard={title=title,subtitle=label,tint=tint,stageTint=stageTint,w=w,h=46,step=step,icon=icon,cx=visible and p and p.x or screen.x*0.5,
            y=visible and p and p.y-104*k or math.max(12,screen.y*0.11)}
    end
    local function drawRibbon()
        local x,y,w,hh=ribbonDraw.x,ribbonDraw.y,ribbonDraw.w,ribbonDraw.h
        local total=#history
        card(x,y,w,hh)
        for i,v in ipairs(history) do
            local dx=x+(7+64*(i-1))*k
            local tint=v.double and colors.mint or colors.blue
            local age=math.max(0,now-v.at)
            rect(dx-1*k,y+6*k,24,24,panel.theme.rim,8)
            image(texture(v.id),dx,y+7*k,22,22,false,7)
            local who=v.double and "Клон" or "Герой"
            local stamp=string.format("%.1fс",age)
            text(dx+40*k,y+11*k,who,tint,math.min(9.5,9.5*32/math.max(1,width(who,9.5))))
            text(dx+40*k,y+24*k,stamp,colors.white,math.min(11,11*32/math.max(1,width(stamp,11))))
            if i<total then rect(dx+58*k,y+9*k,1,18,colors.slot,0) end
        end
    end
    local mode=live and (modes[clone.mode] or modes.manual) or waiting
    if live and session.escape and not session.escape.free then mode=modes.escort
    elseif live and clone.mode=="escort" then
        if clone.target then mode=modes.battle elseif clone.camp then mode=modes.forest end
    end
    local action=(clone.action or "Готов"):gsub("%s+"," "):gsub("^ ",""):gsub(" $","")
    local wait,delay=Combat.returnTime(clone,Data.curtime or now)
    if live and wait and wait>0 and action=="Вручную" then
        local seconds=wait<=1 and string.format("%.1f",math.max(1,math.ceil(wait*10-0.000001))/10) or math.ceil(wait)
        action="Возврат "..seconds.."с"
    else wait=nil end
    local accent=mode[3]
    if action=="Лес" or action=="Разведка" then accent=colors.purple end
    if action=="Нет пути" or action=="Повтор" or action=="Контроль" then accent=colors.red end
    local ttl=live and clone.ttl or 0
    if ttl>0 and clone.expiry then
        local left=clone.expiry-Combat.clock(Data.curtime)
        ttl=math.max(0,math.min(left,ttl))
    end
    local remaining=ttl>0 and ((clone.estimated and (panel.family==2 and "~" or "≈") or "")..(ttl<=3 and string.format("%.1f",math.ceil(ttl*10-0.000001)/10) or math.ceil(ttl)).."с") or nil
    if live and not remaining then remaining="—" end
    local timeColor=ttl>0 and ttl<=3 and m.expiryLight() and colors.gold or accent
    local ratio=math.max(0,math.min(1,ttl/math.max(1,clone.life or 1)))
    if not live then action,remaining,ratio,timeColor=Engine.hud.summonStatus() end
    if remaining=="–" then remaining="—" end
    local ready=not live and remaining=="OK"
    if ready~=panel.summonReady then
        panel.summonReady=ready
        panel.readyAt=ready and Data.curtime or nil
    end
    local targetName,distance,portrait
    if target then
        local id=N.GetUnitName(target) or ""
        if clone.id~=id then
            local name=GameLocalizer and GameLocalizer.FindNPC and GameLocalizer.FindNPC(id)
            clone.id=id
            clone.name=name and name~="" and name~=id and name or id:gsub("^npc_dota_hero_",""):gsub("_"," ")
            clone.name=clone.name:gsub("%s+"," "):gsub("^ ",""):gsub(" $","")
            local real=id:match("^npc_dota_hero_") and not id:find("dummy",1,true) and not id:find("target",1,true)
            clone.image=real and ("panorama/images/heroes/icons/"..id.."_png.vtex_c") or nil
        end
        targetName,portrait=clone.name,clone.image
        distance=tostring(math.floor(pos(clone.ref):Distance2D(pos(target))+0.5))
    end
    Engine.hud.updateMotion(live,target,ttl,lockCard and marker)
    local overhead,clockWidth,returning
    returning=action:match("^Возврат ")~=nil
    if live and m.hud() then
        local p,visible=(pos(clone.ref)+Vector(0,0,N.GetHealthBarOffset(clone.ref))):ToScreen()
        if visible and p then
            k=badgeScale
            local targetName=not returning and m.readNumber(m.badgeDetails,1,3,1)~=3 and targetName or nil
            clockWidth=remaining and math.max(24,width(remaining,13)+5) or 24
            local n=panel.skin and panel.skin.n or 0
            local cut=n==6 or n==7
            local details=m.readNumber(m.badgeDetails,1,3,1)
            local healthWidth=math.max(23,width("100%",11.5)+1)
            local distWidth=details==1 and math.max(18,width(distance or "",11.5)+1) or 0
            local upper=(n==6 and 53 or n==0 and 41 or 41)+math.max(clockWidth+4,30)+width(action,14)
            local lower=targetName and ((cut and 25 or 16)+20+math.min(124,width(targetName,13))+5+healthWidth+
                (distWidth>0 and 5+distWidth or 0)) or 0
            local w=math.ceil(math.min(254,math.max(94,upper,lower)))
            if returning then
                clockWidth=remaining and width(remaining,13)+8 or 0
                w=math.ceil(28+width(action,13)+3+clockWidth+6)
            end
            local h=panel.skin and (targetName and 55 or 32) or targetName and 52 or 28
            overhead=place(p.x,p.y-math.max(12,m.readNumber(m.offset,15,95,43)-3)*worldScale-(h-6)*k,w,h)
            k=worldScale
        end
    end
    if lockCard then k=badgeScale lockCard.box=place(lockCard.cx,lockCard.y,lockCard.w,lockCard.h) k=worldScale end
    if zones then Engine.hud.zones(k,screen,occupied) end
    if ribbonDraw then
        k=hudScale
        drawRibbon()
        k=worldScale
    end
    if lockCard and lockCard.box then
        local x,y=lockCard.box.x,lockCard.box.y
        k=badgeScale
        Engine.hud.lockBadge(x,y,lockCard.w,k,lockCard)
        local size=math.min(13,(lockCard.w-51)*13/math.max(1,width(lockCard.title,13)))
        local center=x+(lockCard.w+37)*k/2
        text(center,y+15*k,lockCard.title,colors.white,size,font)
        text(center,y+30*k,lockCard.subtitle,colors.white,10,font)
        k=worldScale
    end
    if overhead then
        k=badgeScale
        local details=m.readNumber(m.badgeDetails,1,3,1)
        local targetName=not returning and details~=3 and targetName or nil
        local x,y,w,h=math.floor(overhead.x+0.5),math.floor(overhead.y+0.5),overhead.w/k,overhead.h/k
        local theme=panel.theme
        if returning then
            local s=panel.skin
            local rad=math.min(h*0.5,s and s.r or 15)
            local p0,q0=Vec2(x,y),Vec2(x+w*k,y+h*k)
            Engine.hud.shadow(p0,q0,rad*k,8*k,true)
            if panel.tagBlur then Engine.hud.frost(p0,q0,rad*k,true) end
            if s then
                Engine.hud.fill(x,y,w*k,h*k,s.bg,rad*k)
                Engine.hud.bevel(x,y,w,h,k,rad)
            else Engine.hud.lens(x,y,w*k,h*k,rad*k,k,false) end
            local cy=y+(h/2-1.5)*k
            local ink=s and s.b or theme.violet
            image(texture(D),x+6*k,cy-8.5*k,17,17,false,8.5)
            local aw=width(action,13)
            text(x+(28+aw/2)*k,cy,action,colors.white,13,nil,nil,true)
            if remaining then
                local cw=width(remaining,13)
                text(x+(28+aw+7+cw/2)*k,cy,remaining,panel.events.alarm and colors.gold or ink,13)
            end
            local pad=math.max(8,rad*0.66)
            local len=w-2*pad
            rect(x+pad*k,y+(h-5)*k,len,2,theme.chip,1)
            local amount=len*math.max(0,math.min(1,wait and wait/delay or ratio))
            rect(x+pad*k,y+(h-5)*k,amount,2,ink,1)
            Engine.hud.flow(x+pad*k,y+(h-5)*k,amount,2,k,ink,0.13)
        elseif panel.skin then
            local p=Engine.hud.pen(x,y,k)
            local s=p.s
            local n=s.n
            local ink=colors.white
            local clock=remaining or ""
            local c=s.a
            local cw=math.max(clockWidth+4,30)
            local a,b=6,w-cw-7
            local cut=n==7 or n==6
            if panel.alpha<100 then
                local round=(n==4 or n==7) and 4 or n==6 and 7 or (n==8 or n==9) and 6 or n==10 and 8 or n==1 and 9 or s.r
                local l,t,u,v,rad=Engine.hud.pixelBox(x,y,w*k,h*k,round*k)
                if l then
                    local p0,q0=Vec2(l,t),Vec2(u,v)
                    Engine.hud.shadow(p0,q0,rad,8*k,true)
                    if panel.tagBlur then Engine.hud.frost(p0,q0,rad,true) end
                end
            end
            local events=panel.events
            local function put(name,l,r,cy,size,tint,side)
                if not name or name=="" or r<=l then return end
                local len=math.max(1,width(name,size))
                local fit=math.min(size,(r-l)*size/len)
                if fit<size then fit=math.max(1,math.floor(fit*k))/k end
                local center=(l+r+(side or 0)*math.max(0,r-l-width(name,fit)))/2
                local wave=Engine.hud.waveText(name,action) and 0 or cy==39 and side==-1 and 0.13 or nil
                text(x+center*k,y+cy*k,name,tint,fit,nil,wave,true)
            end
            local function motion(l,t,len,tint)
                Engine.hud.shimmer(x+l*k,y+t*k,len,k,0.47,tint,1.6)
            end
            if n==7 then
                p.box(0,0,w,h,s.bg,4)
                p.box(1,1,w-2,h-2,s.tray,3)
                p.box(6,5,20,20,s.fill,2)
                p.box(b,5,cw,19,s.yellow,2)
                p.box(8,27,w-16,1,s.rim)
                motion(6,2,w-12,ink)
                a=7
            elseif n==6 then
                p.box(0,0,w,h,s.bg,7)
                p.box(4,6,3,18,c,1.5)
                p.box(11,4,22,22,s.fill,5)
                a=13
                b=b-5
                p.box(b,5,cw,19,s.fill,2)
                if targetName then p.box(11,27,w-25,20,s.dark,2) end
            elseif n==1 then
                p.box(0,0,w,h,s.bg,9)
                p.box(4,4,22,22,s.fill,7)
                p.box(b,4,cw,21,s.fill,7)
                if targetName then p.box(4,28,w-8,20,s.tray,6) end
            elseif n==4 then
                p.box(0,0,w,h,s.bg,4)
                p.box(4,4,22,22,s.tray,8)
                p.box(b,5,cw,20,s.fill,6)
                if targetName then p.box(10,27,w-20,1,s.rim) end
            elseif n==8 then
                p.box(0,0,w,h,s.bg,6)
                p.box(2,2,w-4,23,ink,4)
                p.box(b,2,cw+4,23,s.a,3)
            elseif n==9 then
                p.box(0,0,w,h,s.bg,6)
                p.ring(16,15,11,1,s.rim,1)
                p.ring(16,15,11,ratio,s.a,1.6)
                a=7
                if targetName then p.box(7,28,w-14,1,s.rim) end
            elseif n==10 then
                p.box(0,0,w,h,s.bg,8)
                p.box(4,4,22,22,s.tray,5)
                p.box(b,5,cw,20,s.dark,6)
            else
                if not s.free then Engine.hud.surface(x,y,w,h,k,s.r,false,nil) end
                p.frame(w,h,s.a,true,true)

                if n==2 then
                    if targetName then p.box(4,27,w-8,21,s.tray,2) end
                    p.box(b,5,cw,20,s.dark,4)
                    p.box(b+1,6,cw-2,18,s.fill,3)
                    p.box(4,4,22,22,s.tray,4)
                    motion(b+3,23,cw-6,s.b)
                    a=6
                end
            end
            local actualRound=(n==4 or n==7) and 4 or n==6 and 7 or (n==8 or n==9) and 6 or n==10 and 8 or n==1 and 9 or s.r

            Engine.hud.reflection(x+math.max(9,actualRound)*k,y+2*k,w-2*math.max(9,actualRound),18,k,n*0.154)
            if panel.shine and events.response>0 then
                local u=events.response
                p.box(a+22,23,math.max(0,b-8-a-22)*(1-u),1.5,s.sweep,0.75)
            end
            local ty=n==8 and 13 or 15
            Engine.hud.actionIcon(action,mode,x+a*k,y+(ty-9)*k,k,n==9 and 9 or n==4 and 6 or 4,n==8 and colors.ink or s.b)
            put(action,a+22,b-4,ty,14,n==8 and colors.ink or n==3 and s.a or ink,-1)
            local onLight=n==7 or n==8
            put(clock,b+1,b+cw-1,ty,13,onLight and colors.ink or events.alarm and colors.gold or n==1 and s.b or c)
            local left,right=8,w-8
            if cut then left,right=12,w-13 end
            if targetName then
                local health=math.ceil(events.hp).."%"
                local hpW=math.max(23,width("100%",11.5)+1)
                local distW=details==1 and math.max(18,width(distance or "",11.5)+1) or 0
                local nameX=left+20
                local maxName=math.max(12,right-nameX-hpW-5-(distW>0 and distW+5 or 0))
                local name=fitName(targetName,maxName,13)
                local endName=nameX+math.min(maxName,width(name,13)+1)
                local hpX=endName+5
                if portrait then image(portrait,x+left*k,y+31*k,16,16,false,8)
                else text(x+(left+8)*k,y+39*k,"",s.b,12,icons) end
                put(name,nameX,endName,39,13,ink,-1)
                put(health,hpX,hpX+hpW,39,11.5,events.hp<25 and colors.red or s.b,-1)
                if details==1 then put(distance,hpX+hpW+5,math.min(right,hpX+hpW+5+distW),39,11.5,ink,-1) end
                local span=math.max(0,endName-nameX)
                if events.trail-events.hp>0.1 then
                    p.box(left+20,47,span*events.trail/100,1.4,colors.gold)
                    p.box(left+20,47,span*events.hp/100,1.4,s.b)
                    Engine.hud.flow(x+(left+20)*k,y+47*k,span*events.hp/100,1.4,k,s.b,0.13)
                end
                if events.acquire>0 then
                    Engine.hud.focusSweep(x+(left+20)*k,y+28*k,span,k,events.acquire,s.b)
                end
            end
            if ttl>0 then
                local len=right-left
                if n==6 or n==8 then
                    p.segments(left,h-6,len,3,n==6 and 5 or 12,ratio,n==6 and s.b or c)
                elseif n==7 then
                    p.rail(left,h-6,len,ratio,s.b)
                elseif n==10 then p.rail(8,h-5,w-16,ratio,c)
                elseif n==4 then
                    p.box(left,h-5,len,2,s.faint,1)
                    p.box((w-len*ratio)*0.5,h-5,len*ratio,2,c,1)
                    Engine.hud.flow(x+(w-len*ratio)*0.5*k,y+(h-5)*k,len*ratio,2,k,c,0.22)
                else
                    p.box(left,h-5,len,2,s.faint,1)
                    Combat.gradient(x+left*k,y+(h-5)*k,len*ratio*k,2*k,c,s.b,k)
                    Engine.hud.flow(x+left*k,y+(h-5)*k,len*ratio,2,k,c,0.22)

                end
            end
            -- Lay the single closed border over all fills and reflections.
            Engine.hud.bevel(x,y,w,h,k,actualRound,false,true,n==7 and s.a or nil)
        else
            local p0,q0=Vec2(x,y),Vec2(x+w*k,y+h*k)
            Engine.hud.shadow(p0,q0,13*k,8*k,true)
            if panel.tagBlur then Engine.hud.frost(p0,q0,13*k,true) end
            Engine.hud.lens(x,y,w*k,h*k,13*k,k,false)
            local cy=y+13*k
            Engine.hud.reflection(x+13*k,y+2*k,w-26,15,k,0.2)
            Engine.hud.actionIcon(action,mode,x+6*k,cy-9*k,k,7,accent)
            local right=remaining and w-math.max(43,clockWidth+6) or w-5
            local fit=math.min(14,(right-28)*14/math.max(1,width(action,14)))
            if fit<14 then fit=math.max(1,math.floor(k*fit))/k end
            local aw=math.min(right-28,width(action,fit))
            text(x+(28+aw*0.5)*k,cy,action,colors.white,fit,nil,0,true)
            if remaining then text(x+(w-4-clockWidth/2)*k,cy,remaining,timeColor,12,nil,nil,true) end
            if targetName then
                rect(x+5*k,y+25*k,w-10,21,theme.slot,10)
                if portrait then image(portrait,x+7*k,y+27*k,17,17,false,8.5)
                else text(x+16*k,y+35*k,"",colors.gold,13,icons) end
                local hpLabel=math.ceil(panel.events.hp).."%"
                local hpW=math.max(23,width("100%",11.5)+1)
                local distW=details==1 and math.max(18,width(distance or "",11.5)+1) or 0
                local nameX=28
                local maxName=math.max(12,w-8-nameX-hpW-5-(distW>0 and distW+5 or 0))
                local short=fitName(targetName,maxName,13)
                local span=math.min(maxName,width(short,13)+1)
                local hpX=nameX+span+5
                text(x+(nameX+span/2)*k,y+35*k,short,colors.white,13,nil,0.13,true)
                text(x+(hpX+hpW/2)*k,y+35*k,hpLabel,colors.dim,11.5,nil,nil,true)
                if details==1 then text(x+(hpX+hpW+5+distW/2)*k,y+35*k,distance,colors.dim,11.5,nil,nil,true) end
                local health=math.max(0,math.min(1,hp(target)/100))
                rect(x+nameX*k,y+43*k,span,1.5,colors.ink,1)
                Combat.gradient(x+nameX*k,y+43*k,span*health*k,1.5*k,colors.red,health<=0.3 and colors.red or colors.gold,k)
            end
            if ttl>0 then lifeBar(x+7*k,y+(h-4)*k,w-14,ratio,theme.accent,false) end
        end
    end
    if show then
        k=hudScale
        local x,y=px,py
        local theme=panel.theme
        local owner=live and clone.unit or hero
        local unit=live and clone.ref or hero.ref
        local slots=panel.slots
        local inventory=panel.inventory or {}
        panel.inventory=inventory
        local itemsUsed=0
        if not m.spellPanel() then
            if panel.unit~=unit or panel.t~=Data.curtime or panel.inventoryTick~=session.frameTick or panel.session~=session then
                panel.unit,panel.t,panel.inventoryTick,panel.session=unit,Data.curtime,session.frameTick,session
                local source=live and clone or main
                if source.slotTime==session.frameTick and source.slotAt==Data.curtime and source.slotOwner==unit and source.slotItems then
                    for i=0,5 do slots[i]=source.slotItems[i] end
                else
                    for i=0,5 do slots[i]=slotItem(unit,i) end
                end
            end
            for i=0,5 do
                local ref=slots[i]
                local id=validRef(ref) and itemName(ref)
                if id and id~="" then
                    itemsUsed=itemsUsed+1
                    local entry=inventory[itemsUsed] or {}
                    inventory[itemsUsed]=entry
                    entry.ab,entry.id,entry.index=ref,id,i
                else slots[i]=nil end
            end
        end
        for i=#inventory,itemsUsed+1,-1 do inventory[i]=nil end
        local mixed=itemsUsed>0 and itemsUsed<3
        local spells=itemsUsed<3 and 4 or 0
        local totalTiles=spells+itemsUsed
        local equipped=itemsUsed>=3
        local function box(dx,dy,w,h,c,r)
            rect(x+dx*k,y+dy*k,w,h,c,r)
        end
        local function bar(l,t,w,h,c,r,seed,segment)
            if w<=0 or h<=0 then return end
            box(l,t,w,h,c,r)
            Engine.hud.flow(x+l*k,y+t*k,w,h,k,c,seed or (l*0.004+t*0.017),segment)
        end
        local label,state
        local readyBadge,readyDial
        local function controlCaption(str,l,r,cy,size,tint)
            local id=str:match("^Hex") and "item_sheepstick" or str:match("^BT") and THORN or str:match("^Atos") and "item_rod_of_atos"
            if id and m.timeline() and r-l>=36 then
                local time=str:match("%d+%.%d+")
                if time then
                    local start=(l+r-15-width(time,size))*0.5
                    image(texture(id),x+start*k,y+(cy-6.5)*k,13,13,false,2)
                    text(x+(start+15+width(time,size)*0.5)*k,y+cy*k,time,tint,size)
                    return true
                end
            end
        end
        local function caption(str,left,right,cy,size,tint,align)
            if controlCaption(str,left,right,cy,size,tint) then return end
            if not str or str=="" then return end
            local length=math.max(1,width(str,size))
            local span=right-left
            if span<=0 then return end
            local fit=length>span and math.max(1,math.floor(k*size*span/length))/k or size
            local pad=math.max(0,span-width(str,fit))*0.5
            local center=(left+right)*0.5+(align or 0)*pad
            local match=Engine.hud.waveText
            local wave=match(str,label) and 0 or (match(str,state) or str=="Арсенал" or str=="Предметы" or str=="Способности") and 0.16 or match(str,targetName) and 0.13 or nil
            text(x+center*k,y+cy*k,str,tint,fit,nil,wave)
        end
        local function readyProgress()
            if not (panel.signals and panel.readyAt and panel.motion>0) then return 1 end
            local f=math.min(1,math.max(0,(Data.curtime-panel.readyAt)*panel.motion/0.28))
            return 1-(1-f)^3
        end
        readyBadge=function(l,t,w,h,r,ink)
            local theme=panel.theme
            local tint=ink or (panel.skin and panel.skin.b or theme.ice)
            local rr=math.min(r,h*0.5,w*0.5)
            local px,py=x+l*k,y+t*k
            if panel.alpha<100 then
                box(l,t,w,h,theme.well,rr)
                box(l+1,t+1,w-2,h-2,theme.pebble,math.max(0,rr-1))
                local a,b,c,d,rad=Engine.hud.pixelBox(px,py,w*k,h*k,rr*k)
                if a then
                    Engine.hud.outline(a,b,c,d,rad,panel.skin and panel.skin.contour or theme.contour,math.max(1,k))
                end
            end
            local size=math.min(10.5,h-7,w*0.27)
            local fontSize=math.min(13,h*0.63)
            local labelW=width("OK",fontSize)
            local group=size+4+labelW
            if group>w-7 then
                fontSize=math.max(9,fontSize*(w-7)/group)
                labelW=width("OK",fontSize)
                size=math.max(6,math.min(size,w-7-labelW-4))
                group=size+4+labelW
            end
            local left=l+(w-group)/2
            local cy=t+h/2-(panel.skin and panel.skin.n==2 and 1.2 or 0)
            Engine.hud.checkMark(x+(left+size*0.5)*k,y+cy*k,size*k,k,tint,readyProgress())
            text(x+(left+size+4+labelW*0.5)*k,y+cy*k,"OK",tint,fontSize)
        end
        readyDial=function(cx,cy,r,tint,below)
            local theme=panel.theme
            local f=readyProgress()
            local width=math.max(1.5,2.1*k)
            local rr=r*k
            local px,py=x+cx*k,y+cy*k
            if panel.alpha<100 then
                box(cx-r,cy-r,r*2,r*2,panel.skin and panel.skin.dark or theme.well,r)
                local a,b,c,d,rad=Engine.hud.pixelBox(px-rr,py-rr,rr*2,rr*2,rr)
                if a then
                    Engine.hud.outline(a,b,c,d,rad,tint,width)
                end
            end
            local tickSize=math.min(11.5,r*0.60)
            Engine.hud.checkMark(px,py+(below and 0 or -r*0.34)*k,tickSize*k,k,tint,f)
            local fontSize=math.min(12,r*0.62)
            text(px,y+(below and cy+r+6 or cy+r*0.30)*k,"OK",tint,fontSize)
        end
        local row=hPanel-(panel.skin and panel.skin.n==3 and 46 or 48)
        if not panel.skin then
            Engine.hud.shadow(Vec2(x,y),Vec2(x+sz.w*k,y+hPanel*k),12*k,18*k)
            Engine.hud.frost(Vec2(x,y),Vec2(x+sz.w*k,y+hPanel*k),12*k)
            Engine.hud.lens(x,y,sz.w*k,hPanel*k,12*k,k,true)
        end
        local function wash(dx,dy,w,h,r,c1,c2,c3,c4,base)
            Engine.hud.wash(x+dx*k,y+dy*k,w*k,h*k,r*k,c1,c2,c3,c4,base)
        end
        local function pod(dx,dy,w,h,r,fill)
            box(dx,dy,w,h,fill,r)
        end
        if not panel.skin then
            pod(8,7,35,35,12,panel.active and theme.pebble or theme.island)
            image(texture(D),x+11*k,y+10*k,29,29,false,10)
            pod(7,row-5,246,42,9,theme.bed)
        end
        label=action
        if live and clone.mode=="lane" then
            if action=="Телепорт" and clone.teleport and laneNames[clone.teleport.lane] then
                label=clone.teleport.relief and "Защита базы" or ("ТП • "..laneNames[clone.teleport.lane])
            elseif action=="Пуш" then label=laneNames[clone.track] or "По линии"
            elseif action=="Осада" and seen(clone.orders.target) then
                local u=clone.orders.target
                label=string.format("%s %d%%",structureNames[E.GetClassName(u)] or (u==session.ancient and "Трон" or "Осада"),math.ceil(hp(u)))
            end
        end
        local lastSeconds=panel.events.alarm
        local health=live and math.max(0,math.min(100,hp(clone.ref))) or 0
        local count=live and next(session.images) and Engine.hud.count() or 0
        state=mode[1]
        if live and targetName then
            state=clone.pushCount and ("1 × "..clone.pushCount) or clone.strategyName or clone.intent or state
        elseif live and clone.mode=="lane" and action=="Пуш" then state="ПУШ"
        elseif not live then state=mixed and "Арсенал героя" or equipped and "Предметы героя" or "Способности героя" end
        if live and state==label then state=mode[1] end
        if live and clone.pin and clone.mode=="lane" then state="Фикс · "..laneNames[clone.pin] end
        if live and count>0 then state=state.." · M×"..count end
        local tpProgress
        if live and has(clone.ref,"modifier_teleporting") then
            local left=Combat.remaining(clone.ref,"modifier_teleporting")
            if left>0 and left<=15 then
                state=string.format("ТП %.1fс",math.ceil(left*10-0.000001)/10)
                local start=clone.teleport and clone.teleport.channelAt
                if start then tpProgress=math.max(0,now-start)/math.max(0.01,left+now-start) end
            end
        elseif live and clone.mode=="lane" and action=="Волна" and not clone.pin and count==0 then
            local lane=clone.track or project(clone.pos).lane
            if laneNames[lane] then state="Пуш · "..laneNames[lane] end
        end
        local skin=panel.skin
        local n=skin and skin.n
        local pen=skin and Engine.hud.pen(x,y,k)
        local grid=n==9
        if skin then
            local a,b=skin.a,skin.b
            local ink=colors.white
            local activeEdge=hover or panel.active
            local function surface(l,t,w,h,rad,blur)
                Engine.hud.surface(x+l*k,y+t*k,w,h,k,rad or skin.r,blur or panel.tagBlur and "tag",blur and 13 or 6)
            end
            local function rim(l,t,w,h,rad)
                Engine.hud.bevel(x+l*k,y+t*k,w,h,k,rad or skin.r,activeEdge)
            end
            local time=a
            local clock=remaining or ""
            local progress=math.max(0,math.min(1,wait and wait/delay or tpProgress or ratio))
            local function track(l,t,w,seg)
                local f=math.min(1,math.max(0,progress))
                if seg then
                    local step=w/seg
                    for i=0,seg-1 do
                        box(l+i*step,t,step-1,3,skin.faint,0)
                        bar(l+i*step,t,(step-1)*math.min(1,math.max(0,f*seg-i)),3,time,0,-i*0.085,true)
                    end
                else
                    box(l,t,w,2,skin.faint,1)
                    if f>0 then
                        Combat.gradient(x+l*k,y+t*k,w*k*f,2*k,time,b,k)
                        Engine.hud.flow(x+l*k,y+t*k,w*f,2,k,b,t*0.023)
                    end
                end
            end
            local hpText=live and ("HP "..math.ceil(health).."%") or ""
            local function sub(l,r,cy)
                local split=live and r-49 or r
                caption(fitName(state,split-l,11),l,split,cy,11,live and clone.incoming and colors.red or b,-1)
                if live then caption(hpText,split+2,r,cy,11,health<=25 and colors.red or ink,1) end
            end
            local function light(l,t,w,rate,c,thickness)
                Engine.hud.shimmer(x+l*k,y+t*k,w,k,rate,c,thickness)
            end
            local function segments(l,t,w,h,steps,value,gap,c)
                local step=(w+gap)/steps
                for j=0,steps-1 do
                    local size=(step-gap)
                    box(l+j*step,t,size,h,skin.faint,0)
                    bar(l+j*step,t,size*math.min(1,math.max(0,value*steps-j)),h,c,0,-j*0.09+t*0.007,true)
                end
            end
            local life=live and math.max(0,math.min(1,health/100)) or progress
            local short=live and state or mixed and "Арсенал" or equipped and "Предметы" or "Способности"
            if not live then time=timeColor end
            local clockInk=lastSeconds and colors.gold or time
            if n==1 then
                surface(0,0,260,hPanel,9,true)
                box(0,0,260,hPanel,skin.bg,9)
                rim(0,0,260,hPanel,9)
                box(5,5,38,38,skin.dark,7)
                image(texture(D),x+8*k,y+8*k,32,32,false,6)
                caption(label,50,189,14,14,ink,-1)
                sub(50,191,32)
                box(204,2,43,43,skin.tray,21.5)
                if clock~="OK" then
                    pen.ring(225.5,23.5,19.5,1,skin.faint,1.6)
                    pen.ring(225.5,23.5,19.5,progress,time,2.4)
                end
                if clock=="OK" then readyDial(225.5,23.5,20.5,b,false)
                else caption(clock,207,244,23,16,live and not lastSeconds and b or clockInk) end
                box(50,41,136,2,skin.rim,1)
                bar(50,41,136*life,2,b,1)
                box(6,row-5,248,44,skin.tray,7)
                rim(6,row-5,248,44,7)
                light(11,row+39,238,0.32,a,1.3)
            elseif n==2 then
                surface(0,0,260,hPanel,skin.r,true)
                pen.frame(260,hPanel,a)
                rim(0,0,260,hPanel)
                wash(5,5,250,22,6,skin.soft,skin.bg,skin.bg,skin.soft,skin.bg)
                Engine.hud.reflection(x+9*k,y+5*k,181,20,k,0.2)
                box(7,row-5,246,42,skin.tray,6)
                rim(7,row-5,246,42,6)
                                image(texture(D),x+8*k,y+6*k,18,18,false,3)
                caption(label,33,195,14,14,ink,-1)
                if clock~="OK" then
                    box(199,5,54,20,skin.dark,6)
                    caption(clock,205,249,15,14,clockInk)
                else
                    readyBadge(197,5,55,22,6,b)
                end
                sub(10,248,35)
                if live or clock~="OK" then
                    track(8,43,244)
                end
            elseif n==3 then
                surface(0,0,260,hPanel,0,true)
                pen.frame(260,hPanel,a)
                rim(0,0,260,hPanel,0)
                box(7,9,246,33,skin.dark,0)
                image(texture(D),x+10*k,y+11*k,28,28,false,5)
                caption(label,44,190,18,14,ink,-1)
                if clock=="OK" then readyBadge(199,12,48,25,5,b) else caption(clock,193,245,18,15,clockInk,1) end
                sub(44,245,34)
                track(8,43,244,20)
                box(7,row-4,246,41,skin.tray,0)
                rim(7,row-4,246,41,0)
                light(4,3,252,0.24,ink)
            elseif n==4 then
                surface(0,0,260,44,4,true)
                wash(0,0,260,44,4,skin.soft,skin.bg,skin.bg,skin.soft,skin.bg)
                rim(0,0,260,44,4)
                caption(label,7,101,12,14,ink,-1)
                caption(fitName(short,92,11),7,100,30,11,b,-1)
                if clock=="OK" then readyBadge(108,8,44,22,7,b) else caption(clock,103,157,18,21,clockInk) end
                caption(live and hpText or "Двойник",159,253,12,14,ink,1)
                caption(live and mode[1] or "Призыв",159,253,30,11,b,1)
                box(105,33,50,3,skin.tray,1.5)
                bar(105,33,50*progress,3,time,1.5)
                Combat.gradient(x+7*k,y+40*k,93*k,1.4*k,b,theme.fade,0.7*k)
                Combat.gradient(x+160*k,y+40*k,93*k,1.4*k,theme.fade,b,0.7*k)
                surface(3,row-4,254,42,5,false)
                wash(3,row-4,254,42,5,skin.soft,skin.soft,skin.bg,skin.bg,skin.soft)
                rim(3,row-4,254,42,5)
                light(7,40,95,0.49,ink)
                light(158,40,95,0.49,ink)
            elseif n==5 then
                surface(0,0,260,46,3,true)
                wash(0,0,260,46,3,skin.bg,skin.bg,skin.soft,skin.soft,skin.soft)
                rim(0,0,260,46,3)
                surface(3,row-4,254,40,5,false)
                box(3,row-4,254,40,skin.bg,5)
                caption(label,6,99,13,14,a,-1)
                caption(fitName(short,93,11),6,99,32,11,b,-1)
                if not Engine.hud.stroke() and not (Render and Render.Circle) then track(110,44,40) end
                box(109,2,42,42,skin.bg,21)
                if clock=="OK" then readyDial(130,23,20,b,false)
                else
                    pen.ring(130,23,19.7,1,skin.rim,1)
                    pen.ring(130,23,19.7,progress,time,2.4)
                    caption(clock,112,148,23,18,clockInk)
                end
                caption(live and hpText or "Двойник",161,254,13,14,ink,1)
                caption(live and mode[1] or "Призыв",161,254,32,11,b,1)
                Combat.gradient(x+7*k,y+43*k,91*k,1.4*k,a,theme.fade,0.7*k)
                Combat.gradient(x+162*k,y+43*k,91*k,1.4*k,theme.fade,a,0.7*k)
                rim(3,row-4,254,40,5)
            elseif n==6 then
                surface(0,0,260,45,7,true)
                box(0,0,260,45,skin.bg,7)
                rim(0,0,260,45,7)
                box(4,5,3,35,a,1.5)
                box(10,4,37,37,skin.fill,7)
                image(texture(D),x+12*k,y+6*k,33,33,false,6)
                caption(label,54,live and 146 or 128,12,14,ink,-1)
                caption(live and hpText or short,live and 149 or 130,202,12,11,b,1)
                segments(54,22,148,5,5,progress,2,b)
                box(54,31,148,7,skin.tray,2)
                bar(54,31,148*life,7,live and health<=25 and colors.red or ink,2)
                box(208,4,47,37,skin.dark,6)
                if clock=="OK" then readyBadge(211,6,41,20,5,b) else caption(clock,210,253,15,16,live and not lastSeconds and ink or clockInk) end
                caption(fitName(live and mode[1] or "Призыв",42,10),210,253,32,10,b)
                surface(4,row-5,252,43,6,false)
                box(4,row-5,252,43,skin.bg,6)
                rim(4,row-5,252,43,6)
            elseif n==7 then
                surface(0,0,260,hPanel,4,true)
                box(0,0,260,hPanel,skin.bg,4)
                rim(0,0,260,hPanel,4)
                box(6,5,3,35,a,1)
                caption(label,14,110,13,14,ink,-1)
                caption(live and hpText or "ДВОЙНИК",114,177,13,12,a,1)
                if clock=="OK" then readyBadge(186,5,68,23,4,b)
                else
                    box(186,5,68,23,lastSeconds and colors.gold or skin.yellow,2)
                    caption(clock,188,252,16.5,18,colors.ink)
                end
                box(14,24,163,6,skin.dark,0)
                bar(14,24,163*life,6,a,0)
                segments(14,34,163,5,22,math.min(1,progress),1.5,b)
                caption(fitName(short,72,10),181,254,37,10,b,1)
                box(6,row-5,248,43,skin.dark,2)
                rim(6,row-5,248,43,2)
                box(9,row-5,242,1,skin.rim,0)
                light(7,row-5,246,0.57,b)
            elseif n==8 then
                surface(0,0,260,45,5,true)
                box(0,0,260,45,skin.bg,5)
                rim(0,0,260,45,5)
                image(texture(D),x+5*k,y+4*k,36,36,false,9)
                rim(5,4,36,36,9)
                caption(label,48,143,11,14,ink,-1)
                caption(live and hpText or short,146,200,11,11,b,1)
                segments(48,22,152,11,12,life,1.5,ink)
                bar(48,36,152*life,2,b,0)
                if clock=="OK" then
                    readyDial(228,17.5,13.7,b,true)
                else
                    box(207,2,42,41,skin.dark,20)
                    pen.ring(228,22.5,18.7,1,skin.faint,2)
                    if not pen.ring(228,22.5,18.7,progress,time,3) then track(209,42,38) end
                    caption(clock,211,245,22,15,clockInk)
                end
                surface(5,row-4,250,42,6,false)
                box(5,row-4,250,42,skin.tray,6)
                rim(5,row-4,250,42,6)
            elseif n==9 then
                surface(0,0,260,hPanel,9,true)
                box(0,0,260,hPanel,skin.bg,9)
                rim(0,0,260,hPanel,9)
                local mid=hPanel/2
                local function gild(dy)
                    Combat.gradient(x+9*k,y+dy*k,92*k,k,skin.rim,skin.foil,0)
                    Combat.gradient(x+101*k,y+dy*k,150*k,k,skin.foil,skin.rim,0)
                end
                gild(4)
                gild(hPanel-5)
                wash(135,9,1,hPanel-18,0,skin.foil,skin.rim,skin.rim,skin.foil,skin.rim)
                box(139,mid-40,117,80,skin.tray,7)
                rim(139,mid-40,117,80,7)
                if panel.shine then
                    Combat.gradient(x+146*k,y+(mid-39)*k,103*k,k,skin.glaze,theme.fade,0)
                    Combat.gradient(x+146*k,y+(mid+38)*k,103*k,k,theme.fade,skin.pearl,0)
                end
                local top=target and 10 or 18
                image(texture(D),x+13*k,y+top*k,32,32,false,16)
                pen.ring(29,top+16,17,1,a,1)
                pen.ring(29,top+16,18.5,progress,b,1.8)
                caption(label,53,132,top+9,14,a,-1)
                caption(fitName(short,79,11),53,132,top+26,11,ink,-1)
                if clock=="OK" then readyBadge(9,top+35,40,19,5,b) else caption(clock,6,52,top+45,13,clockInk) end
                caption(live and hpText or "Двойник",54,132,top+45,12,b,-1)
                box(10,top+55,120,4,skin.tray,1)
                Combat.gradient(x+10*k,y+(top+55)*k,120*life*k,4*k,b,live and colors.mint or b,k)
                Engine.hud.flow(x+10*k,y+(top+55)*k,120*life,4,k,b,0.11)
                light(9,4,242,0.24,a)
            else
                surface(0,0,260,hPanel,8,true)
                wash(0,0,260,hPanel,8,skin.bg,skin.soft,skin.bg,skin.bg,skin.bg)
                rim(0,0,260,hPanel,8)
                box(4,4,49,hPanel-8,skin.tray,6)
                box(56,9,1,hPanel-18,skin.rim,0)
                local cy=hPanel*0.5-15
                Engine.hud.socket(D,x+9*k,y+(cy-19)*k,39*k,time,progress,false,false)
                if clock=="OK" then readyBadge(8,cy+28,41,20,6,b) else caption(clock,4,52,cy+38,20,live and not lastSeconds and ink or clockInk) end
                caption(label,65,251,13,14,ink,-1)
                sub(65,251,31)
                track(64,41,188)
                box(60,row-4,196,41,skin.tray,5)
                rim(60,row-4,196,41,5)
                light(61,row+37,194,0.3,b)
            end
            local l=grid and 9 or n==10 and 64 or 10
            local w=grid and 120 or n==10 and 188 or 240
            if n~=2 then Engine.hud.reflection(x+l*k,y+2*k,w,17,k,n*0.117) end
            if panel.shine and panel.events.response>0 then
                local u=math.max(0,math.min(1,panel.events.response))
                local t=1-u*u
                local span=math.min(45,w*0.32)*math.sin(t*math.pi)
                local center=l+w*(0.14+0.72*t)
                local lineY=(grid or n==3) and 6 or 3
                if span>0.5 then
                    local peak=skin.sweep
                    Combat.gradient(x+(center-span)*k,y+lineY*k,span*k,1.8*k,theme.fade,peak,0.8*k)
                    Combat.gradient(x+center*k,y+lineY*k,span*k,1.8*k,peak,theme.fade,0.8*k)
                end
            end
            if panel.active then box(11,1,238,1,skin.rail,0.5) end
        else
            local clockVisible=remaining and remaining~=""
            local maxLabel=live and 143 or clockVisible and 194 or 247
            caption(label,51,maxLabel,14,14,colors.white,-1)
            caption(fitName(state,maxLabel-52,11),51,maxLabel,32,11,theme.frostText,-1)
            if live then
                local tint=health<=25 and colors.red or health<=50 and colors.gold or theme.violet
                caption(string.format("HP %d%%",math.ceil(health)),146,195,17,11.5,theme.glassText)
                box(149,29,43,4,theme.island,2)
                bar(149,29,43*health/100,4,tint,2)
            end
            if wait or tpProgress then
                box(51,41,141,2,theme.chip,1)
                bar(51,41,141*(wait and wait/delay or tpProgress),2,theme.violet,1)
            end
            if clockVisible then
                if remaining=="OK" then readyBadge(197,8,55,31,11,theme.violet)
                else
                    pod(200,9,51,30,15,lastSeconds and theme.urgent or theme.pebble)
                    caption(remaining,203,248,24,16,lastSeconds and colors.gold or colors.white)
                end
            end
        end
        if grid and targetName then
            local status,tint,progress,second,hex,thorn=Engine.hud.control(target)
            local healthText=math.ceil(hp(target)).."%"
            caption(fitName(targetName,81,14),10,91,80,14,colors.white,-1)
            caption(healthText,93,131,80,11,skin.b,1)
            box(10,89,121,2,skin.faint,1)
            box(10,89,121*panel.events.trail/100,2,colors.gold,1)
            bar(10,89,121*panel.events.hp/100,2,skin.a,1)
            caption(distance.." ед.",10,130,97,11,colors.dim,-1)
            if second then
                local function dual(l,id,seconds,fraction,c)
                    image(texture(id),x+l*k,y+105*k,15,15,false,3)
                    caption(string.format("%.1f",math.ceil(seconds*10-0.000001)/10),l+17,l+53,112,12,c)
                    bar(l,122,53*fraction,2,c,0)
                end
                dual(10,"item_sheepstick",hex,progress,skin.b)
                dual(74,THORN,thorn,second,skin.a)
            elseif status then
                caption(status,10,131,112,12,tint,-1)
                if progress then bar(10,122,121*progress,2,tint,0) end
            end
        elseif n==10 and targetName then
            local status,tint,progress,second,hex,thorn=Engine.hud.control(target)
            box(60,47,196,31,skin.dark,0)
            if portrait then image(portrait,x+64*k,y+51*k,22,22,false,11)
            else text(x+75*k,y+62*k,"",skin.a,13,icons) end
            local space=second and 80 or status and 64 or 1
            local limit=252-space
            caption(fitName(targetName,limit-91,14),90,limit,55,14,colors.white,-1)
            caption(distance.." ед.",90,limit-32,68,10,theme.glassText,-1)
            caption(math.ceil(panel.events.hp).."%",limit-31,limit,68,11,skin.b,1)
            box(90,75,limit-90,1.6,skin.faint,0)
            box(90,75,(limit-90)*panel.events.trail/100,1.6,colors.gold,0)
            bar(90,75,(limit-90)*panel.events.hp/100,1.6,skin.b,0)
            if second then
                local function active(l,id,seconds,f,accent)
                    image(texture(id),x+l*k,y+53*k,15,15,false,1)
                    caption(string.format("%.1f",math.ceil(seconds*10-0.000001)/10),l+16,l+36,61,11,accent)
                    bar(l,71,35*f,2,accent,0)
                end
                active(176,"item_sheepstick",hex,progress,skin.b)
                active(216,THORN,thorn,second,skin.a)
            elseif status then
                caption(status,192,251,61,11,tint)
                if progress then bar(192,71,59*progress,2,tint,0) end
            end
        elseif targetName and (n==4 or n==5 or n==8) then
            local status,tint,progress,second,hex,thorn=Engine.hud.control(target)
            local health=math.max(0,math.min(100,hp(target)))
            local hue=health<=27 and colors.red or skin.a
            local disc=n==8 and 13 or 11
            if panel.tagBlur then
                Engine.hud.frost(Vec2(x+5*k,y+48*k),Vec2(x+110*k,y+76*k),4*k,true)
                Engine.hud.frost(Vec2(x+150*k,y+48*k),Vec2(x+255*k,y+76*k),4*k,true)
            end
            wash(5,48,105,28,4,skin.soft,skin.bg,skin.soft,skin.tray,skin.bg)
            wash(150,48,105,28,4,skin.bg,skin.soft,skin.tray,skin.soft,skin.bg)
            Engine.hud.bevel(x+5*k,y+48*k,105,28,k,4,false,true)
            Engine.hud.bevel(x+150*k,y+48*k,105,28,k,4,false,true)
            box(115,47,30,30,skin.bg,15)
            Engine.hud.bevel(x+115*k,y+47*k,30,30,k,15)
            if portrait then image(portrait,x+(130-disc)*k,y+(62-disc)*k,disc*2,disc*2,false,disc)
            else text(x+130*k,y+62*k,"",hue,14,icons) end
            if panel.events.trail-health>0.1 then pen.ring(130,62,14,panel.events.trail/100,colors.gold,2) end
            if not pen.ring(130,62,14,health/100,hue,2) then bar(9,75,97*health/100,2,hue,1) end
            caption(fitName(targetName,95,14),10,105,55,14,colors.white,1)
            caption(distance.." ед.",10,68,69,11,theme.glassText,-1)
            caption(math.ceil(health).."%",69,105,69,11,hue,1)
            if second then
                local function chip(l,id,seconds,f,accent)
                    image(texture(id),x+l*k,y+51*k,17,17,false,n==8 and 3 or 8.5)
                    caption(string.format("%.1f",math.ceil(seconds*10-0.000001)/10),l+19,l+44,60,12,seconds<=0.55 and colors.gold or accent)
                    box(l,71,43,2,skin.faint,1)
                    bar(l,71,43*f,2,accent,1)
                end
                chip(155,"item_sheepstick",hex,progress,skin.b)
                chip(206,THORN,thorn,second,colors.purple)
            elseif status then
                caption(status,154,251,progress and 59 or 62,12,tint)
                if progress then bar(156,71,93*progress,2,tint,1) end
            else
                caption("Цель",155,250,62,13,skin.b,-1)
            end
        elseif targetName and skin then
            local status,tint,progress,second,hex,thorn=Engine.hud.control(target)
            local health=math.max(0,math.min(100,hp(target)))
            local spent=second and 82 or status and math.min(72,width(status,11)+9) or 0
            local nameEnd=202-spent
            local hr=health<=27 and colors.red or skin.b
            if n==7 or n==2 then
                box(6,48,248,27,skin.tray,4)
                local col=n==7 and skin.b or skin.a
                box(6,52,2,19,col,1)
                box(207,49,46,25,skin.accent,4)
            elseif n==6 then
                if panel.tagBlur then Engine.hud.frost(Vec2(x+4*k,y+48*k),Vec2(x+256*k,y+76*k),6*k,true) end
                box(4,48,252,28,skin.bg,6)
            elseif n~=1 then
                wash(5,47,250,30,skin.r,skin.tray,skin.bg,skin.soft,skin.dark,skin.soft)
            end
            if portrait then
                image(portrait,x+10*k,y+51*k,22,22,false,11)
            else text(x+21*k,y+62*k,"",colors.gold,14,icons) end
            local name=fitName(targetName,nameEnd-41,14)
            caption(name,38,nameEnd-3,58,14,colors.white,-1)
            if n==6 or n==7 then
                local delta=(nameEnd-42)/10
                for i=0,9 do
                    box(38+i*delta,68,delta-1,4,skin.faint,0)
                    if panel.events.trail>health then box(38+i*delta,68,(delta-1)*math.min(1,math.max(0,panel.events.trail/10-i)),4,colors.gold,0) end
                    bar(38+i*delta,68,(delta-1)*math.min(1,math.max(0,health/10-i)),4,hr,0,-i*0.09,true)
                end
            else
                box(38,68,nameEnd-42,3,skin.faint,1.5)
                if panel.events.trail>health then box(38,68,(nameEnd-42)*panel.events.trail/100,3,colors.white,1) end
                local fill=(nameEnd-42)*health/100
                if fill>0 then
                    Combat.gradient(x+38*k,y+68*k,fill*k,3*k,health<=27 and colors.red or skin.a,hr,1.5*k)
                    Engine.hud.flow(x+38*k,y+68*k,fill,3,k,hr,0.27)
                end
            end
            if second then
                local function clockChip(l,id,seconds,f,accent)
                    local clock=string.format("%.1f",math.max(1,math.ceil(seconds*10-0.000001))/10)
                    box(l,50,39,23,skin.dark,math.min(5,skin.r))
                    image(texture(id),x+(l+2)*k,y+52*k,13,13,false,2)
                    caption(clock,l+15,l+37,58.5,11,seconds<=0.55 and colors.gold or accent,1)
                    box(l+3,68,33,2,skin.faint,1)
                    bar(l+3,68,33*f,2,accent,1)
                end
                clockChip(121,"item_sheepstick",hex,progress,colors.mint)
                clockChip(162,THORN,thorn,second,colors.purple)
            elseif status then
                box(nameEnd,51,spent,22,skin.dark,4)
                caption(status,nameEnd+2,200,progress and 59 or 62,11,tint)
                if progress then bar(nameEnd+3,69,(spent-6)*progress,2,tint,1) end
            end

            if n==2 or n==6 or n==7 then Engine.hud.bevel(x+6*k,y+48*k,248,27,k,4,false,true) end
            caption(math.ceil(health).."%",210,250,56,12,hr)
            caption(distance.." ед.",210,250,69,10,theme.glassText)
        elseif targetName then
            pod(8,46,244,31,12,theme.island)
            if portrait then image(portrait,x+12*k,y+50*k,23,23,false,11.5)
            else text(x+23*k,y+61*k,"",colors.gold,14,icons) end
            local status,tint,progress,second,hex,thorn=Engine.hud.control(target)
            local space=second and 82 or status and math.min(73,width(status,11)+9) or 0
            local name=fitName(targetName,149-space,14)
            caption(name,40,189-space,58.5,14,colors.white,-1)
            if second then
                local function timer(left,id,time,fraction,color)
                    local clock=string.format("%.1f",math.ceil(time*10-0.000001)/10)
                    image(texture(id),x+left*k,y+52*k,13,13,false,5)
                    caption(clock,left+14,left+36,58.5,11,time<=0.55 and colors.gold or color,1)
                    box(left,68,36,2.5,theme.chip,1.2)
                    bar(left,68,36*fraction,2.5,color,1.2)
                end
                timer(112,"item_sheepstick",hex,progress,colors.mint)
                timer(153,THORN,thorn,second,colors.purple)
            elseif status then
                caption(status,194-space,189,progress and 58 or 61,11,tint,1)
                if progress then
                    box(194-space,68,space-5,2.5,theme.chip,1.25)
                    bar(194-space,68,(space-5)*progress,2.5,tint,1.25)
                end
            end
            caption(distance.." ед.",193,243,61,11,theme.glassText,1)
            local percent=math.max(0,math.min(1,hp(target)/100))
            local healthWidth=149-space
            box(40,68,healthWidth,2.5,theme.chip,1.2)
            bar(40,68,healthWidth*percent,2.5,percent<0.25 and colors.red or theme.violet,1.25)
        end
        if not skin and remaining~="OK" then
            box(19,hPanel-9,222,3,theme.tray,1.5)
            if remaining and ratio>0 then
                local span=222*ratio
                local start,finish=theme.violet,theme.accent
                Combat.gradient(x+19*k,y+(hPanel-9)*k,span*k,3*k,start,finish,1.5*k)
                Engine.hud.flow(x+19*k,y+(hPanel-9)*k,span,3,k,finish,0.39)
            end
        end
        if targetName and panel.events.acquire>0 then
            local l,len,t=grid and 10 or n==10 and 91 or (n==4 or n==5 or n==8) and 10 or 38,grid and 81 or n==10 and 77 or 94,grid and 71 or 46
            Engine.hud.focusSweep(x+l*k,y+t*k,len,k,panel.events.acquire,skin and skin.b or theme.ice)
        end
        if extra then
            if skin then
                Engine.hud.surface(x,y+extra*k,sz.w,sz.other,k,skin.r,panel.tagBlur and "tag",6)
                Engine.hud.pen(x,y+extra*k,k).frame(sz.w,sz.other,skin.a)
                Engine.hud.bevel(x,y+extra*k,sz.w,sz.other,k,skin.r)
            else
                local p0,q0=Vec2(x,y+extra*k),Vec2(x+sz.w*k,y+(extra+sz.other)*k)
                Engine.hud.shadow(p0,q0,17*k,9*k,true)
                if panel.tagBlur then Engine.hud.frost(p0,q0,17*k,true) end
                Engine.hud.lens(x,y+extra*k,sz.w*k,sz.other*k,17*k,k,false)
            end
            wash(16,extra+10,84,1,0,theme.fade,theme.rim,theme.fade,theme.rim,theme.chip)
            wash(160,extra+10,84,1,0,theme.rim,theme.fade,theme.rim,theme.fade,theme.chip)
            caption("ГЕРОЙ",100,160,extra+10,10,theme.glassText)
        end
        local function tile(order,ab,id,index,isItem)
            local w=30
            local tileY=row
            local radius=skin and skin.tile or 9
            local center=n==10 and 158 or 130
            local span=n==10 and 194 or 240
            local gap=mixed and 6 or 0
            local step=(span-gap)/totalTiles
            if n==4 then step=math.min(step,spells==4 and not mixed and 39 or 35) end
            if n==5 then radius=5 end
            if n==1 then radius=6 end
            if n==2 then radius=5 end
            w=math.min(w,step-1.1)
            local function cx(origin,pitch,idx,count,split)
                return origin+(idx-(count+1)*0.5)*pitch+(isItem and split or -split)*0.5
            end
            local left=cx(center,step,order,totalTiles,gap)-w/2
            if grid then
                local first=math.ceil(totalTiles/2)
                local lower=order>first
                local count=lower and totalTiles-first or first
                local col=lower and order-first or order
                local pitch=count==3 and 37 or 43
                w=30
                left=197.5+pitch*(col-(count+1)*0.5)-w/2
                tileY=hPanel/2+(lower and 3 or -35)
            elseif mixed and order==spells+1 then
                local mid=left+(w-step-gap)/2
                box(mid-0.5,tileY+4,1,22,skin and skin.rim or theme.rim,0.5)
            end
            if extra then
                local other=Engine.hud.counterpart(id,isItem,index)
                local value,color=Engine.hud.state(other)
                local pitch=(240-gap)/totalTiles
                local width=math.min(24,pitch-3)
                local l=cx(130,pitch,order,totalTiles,gap)-width/2
                local top=extra+15
                local rad=skin and math.min(5,skin.tile) or 6
                local dim=value~="Гот."
                box(l,top,width,24,skin and skin.tray or theme.tray,rad)
                image(texture(id),x+l*k,y+top*k,width,24,dim,rad)
                if dim then
                    box(l+1,top+5,width-2,14,skin and skin.opaque or theme.well,math.min(rad,4))
                    caption(value,l+1,l+width-1,top+12,12,color)
                end
                local otherActor=live and main or clone
                local queued=validRef(other) and otherActor.pending and otherActor.pending.ref==other
                local recent=panel.glint and m.itemLight() and validRef(other) and otherActor.lastCast==other
                    and otherActor.lastCastAt and now-otherActor.lastCastAt<0.24
                if queued or recent then
                    local l0,t0,u0,v0,r0=Engine.hud.pixelBox(x+l*k,y+top*k,width*k,24*k,rad*k)
                    if l0 then Engine.hud.outline(l0,t0,u0,v0,r0,queued and colors.mint or (skin and skin.rail or theme.violet),math.max(1,k)) end
                end
                local ready=value=="Гот."
                local fill=ready and 1 or 0
                if validRef(other) then
                    local cd=A.GetCooldown(other) or 0
                    local full=A.GetCooldownLength and A.GetCooldownLength(other) or 0
                    if cd>0 and full>0 then fill=math.max(0,math.min(1,1-cd/full)) end
                end
                box(l+2,top+26,width-4,1.5,skin and skin.faint or theme.island,0.75)
                if fill>0 then
                    box(l+2,top+26,(width-4)*fill,1.5,ready and (skin and skin.a or theme.violet) or color,0.75)
                end
            end
            local actor=live and clone or main
            local pending=actor.pending and ab and actor.pending.ref==ab
            local follow=live and id==THORN and clone.follow and now<clone.follow.untilTime
            local flash=panel.glint and m.itemLight() and ab and ab==actor.lastCast and actor.lastCastAt and now-actor.lastCastAt<0.24
            local edge=follow and colors.gold or pending and colors.mint or flash and (skin and skin.rail or theme.violet) or theme.rim
            if skin and not (follow or pending or flash) then edge=skin.edgeB end
            -- The icon and its border share the square tile; no exterior colored rectangle. 
            local known=validRef(ab) and (isItem or not A.GetLevel or (A.GetLevel(ab) or 0)>0)
            local cd=known and (A.GetCooldown(ab) or 0) or 0
            local fallback=image(texture(id),x+left*k,y+tileY*k,w,30,not known or cd>0,radius,cd>0)
            if fallback and cd>0 then caption(fallback,left+1,left+w-1,tileY+6,9,theme.glassText) end
            if not known or cd>0 then box(left,tileY,w,30,colors.shade,radius) end
            if not known then return end
            if panel.alpha<100 then
                local l,t,u,v,rad=Engine.hud.pixelBox(x+left*k,y+tileY*k,w*k,30*k,radius*k)
                if l then Engine.hud.outline(l,t,u,v,rad,(follow or pending or flash) and edge or skin and skin.contour or theme.contour,math.max(1,0.9*k)) end
            end
            if pending and panel.glint and m.itemLight() then
                local p=actor.pending
                local interval=math.max(0.01,(p.untilTime or now)-(p.sent or now))
                local phase=math.max(0,math.min(1,(now-(p.sent or now))/interval))
                local span=(w-8)*phase
                if span>0.5 then box(left+4,tileY+28,span,1.5,colors.mint,0.75) end
            elseif flash then
                local elapsed=math.max(0,now-actor.lastCastAt)
                local fade=math.max(0,1-elapsed/0.24)
                local span=(w-8)*fade
                if span>1 then box(left+4,tileY+28,span,1,skin and skin.rail or theme.violet,0.5) end
            elseif panel.shine and skin and known and cd<=0 and n~=4 then
                local inset=math.max(3,radius)
                Combat.gradient(x+(left+inset)*k,y+(tileY+1)*k,(w-2*inset)*k,k,skin.glaze,theme.fade,0)
            end
            local color,amount,lastFrame
            if cd>0 then
                local full=A.GetCooldownLength and A.GetCooldownLength(ab) or 0
                local last=cd<1 and m.finishCD()
                lastFrame=last
                local clock=last and string.format("%.1f",math.ceil(cd*10-0.000001)/10) or tostring(math.ceil(cd))
                local square=n==3 or n==6 or n==7
                local bottom=n==2 or n==6 or n==8
                local fontSize=bottom and 13 or 15
                local badge=math.min(w-2,math.max(18,width(clock,fontSize)+6))
                local cx=bottom and left+w-badge/2-1 or left+w/2
                local cy=bottom and tileY+20 or tileY+15
                if not fallback then
                    local h=bottom and 17 or 20
                    box(cx-badge/2,cy-h/2,badge,h,skin and skin.opaque or theme.well,n==9 and 5 or square and 0 or bottom and 3 or 9)
                end
                caption(clock,cx-badge/2,cx+badge/2,fallback and tileY+20 or cy,fontSize,last and colors.mint or colors.white)
                color,amount=last and colors.mint or colors.gold,full>cd and 1-cd/full or 0
            else
                local low=(A.GetManaCost(ab) or 0)>((id==D and hero or owner).mana or 0)
                color,amount=low and colors.blue or colors.mint,1
                if A.CanBeExecuted(ab)~=-1 and not low then color=colors.dim end
            end
            if color==colors.mint and cd<=0 then color=skin and skin.a or theme.violet end
            if skin and cd>0 and not lastFrame then color=skin.b end
            local pulse=skin and Engine.hud.readyGlow(actor,isItem and index or id,ab,known,cd,panel.glint and m.itemLight())
            if pulse and color~=colors.blue and color~=colors.dim then
                local span=(w-6)*math.sqrt(pulse)
                if span>1 then
                    local inset=math.max(0.5,k*0.5)
                    local lo,hi=Vec2(x+left*k+inset,y+tileY*k+inset),Vec2(x+(left+w)*k-inset,y+(tileY+30)*k-inset)
                    if not Engine.hud.native("Rect",lo,hi,skin.rail,math.max(0,radius*k-inset),0,math.max(1,k*math.sqrt(pulse))) then
                        box(left+(w-span)*0.5,tileY+27,span,1.5,skin.rail,0.75)
                    end
                end
            end
            if not skin then
                if cd>0 and amount>0 then
                    box(left+5,tileY+32,w-10,2,theme.island,1)
                    bar(left+5,tileY+32,(w-10)*amount,2,theme.violet,1)
                elseif cd<=0 then bar(left+w/2-3,tileY+32,6,2,color,1) end
                return
            end
            if n==4 then
                box(left+1,tileY+33,w-2,2.5,skin.faint,1)
                bar(left+1,tileY+33,(w-2)*amount,2.5,color,1)
                return
            end
            if skin and panel.reflex and cd<=0 and not pending and not flash then
                local phase=(Data.curtime*panel.motion*0.22-order*0.075)%1
                local span=math.max(0,w-2*radius)*math.sin(math.pi*phase)^2
                if span>2 then box(left+(w-span)*0.5,tileY+1,span,1,skin.pearl,0.5) end
            end
            if skin and cd>0 and cd<1 and panel.glint and m.itemLight() then
                local power=0.5+0.5*math.cos(6.283185*cd*panel.motion)
                local len=(w-4)*(0.4+0.6*power)
                box(left+(w-len)*0.5,tileY+1,len,1.5,Color(152,254,233,math.floor(74+142*power)),0.75)
            end
            if n==2 and cd<=0 then Engine.hud.shimmer(x+left*k,y+(tileY-1)*k,w,k,0.27+index*0.043,skin.b) end
            if n==7 then
                local step=(w+1)/6
                for j=0,5 do
                    local value=math.max(0,math.min(1,amount*6-j))
                    box(left+j*step,tileY+32,step-1,2.4,skin.faint,0)
                    bar(left+j*step,tileY+32,(step-1)*value,2.4,color,0,-j*0.12-order*0.073,true)
                end
            elseif n==9 or n==3 then
                local height=n==9 and 2 or 1.5
                box(left,tileY+31,w,height,skin.dark,0)
                bar(left,tileY+31,w*amount,height,color,0)
            elseif n==5 then
                box(left,tileY+32,w,2,skin.dark,1)
                bar(left+w*(1-amount)/2,tileY+32,w*amount,2,color,1)
            elseif n==6 or n==8 then
                box(left,tileY+32,w,2.4,skin.faint,1)
                bar(left,tileY+32,w*amount,2.4,color,1)
            else
                local progress=false
                if skin and cd>0 and amount>0 and panel.glass and not (follow or pending) then
                    progress=Engine.hud.native("RoundedProgressRect",Vec2(x+(left+0.85)*k,y+(tileY+0.85)*k),
                        Vec2(x+(left+w-0.85)*k,y+(tileY+29.15)*k),color,amount,math.max(0,radius-0.85)*k,math.max(1.2,1.55*k))
                end
                if not progress then
                    box(left+4,tileY+32,w-8,2,theme.tray,1)
                    if skin and color==skin.a then
                        Combat.gradient(x+(left+4)*k,y+(tileY+32)*k,(w-8)*amount*k,2*k,color,skin.b,k)
                        Engine.hud.flow(x+(left+4)*k,y+(tileY+32)*k,(w-8)*amount,2,k,skin.b,-order*0.075)
                    else bar(left+4,tileY+32,(w-8)*amount,2,color,1) end
                end
            end
        end
        for i=1,spells do
            local id=spellRow[i]
            local source=id==D and hero or owner
            tile(i,source.ability_by_name and source.ability_by_name[id],id,i,false)
        end
        for i=1,itemsUsed do
            local entry=inventory[i]
            tile(spells+i,entry.ab,entry.id,entry.index,true)
        end
    end
end
local function register(name,fn)
    CallbacksManager:set(name,fn,SCRIPT_ID)
end
register("OnUpdate",function()
    -- A failed callback leaves its last phase intact. Report on the next tick,
    -- without trapping the original Lua error or flooding the log on every frame.
    if Engine.phase then
        local a=Engine.actor
        local where=a and ((a==clone and "clone." or "hero.")..tostring(a.stage)) or Engine.phase
        if Engine.lastFault~=where then
            Engine.lastFault=where
            report("OnUpdate interrupted at "..where.." mode="..tostring(a and a.mode or "-"))
        end
    end
    Engine.actor,Engine.phase=nil,"restore"
    -- Restore transient routing after a previously interrupted callback. Exceptions propagate.
    session.checking,session.visibility,session.issuing,frameMods=false,nil,false,nil
    rules.override_ui,rules.override_my_data=nil,nil
    Engine.phase="sense"
    Engine.update()
    Engine.phase,Engine.lastFault=nil,nil
end)
register("OnPreReload",function()
    if type(UI)=="table" and UI.__betterArcWarden==instance then UI.__betterArcWarden=nil end
    Engine.hud.savePanel()
end)
register("OnGameEnd",function()
    Engine.hud.savePanel()
    for _,key in ipairs({"mainColor","echoColor"}) do
        if panel[key] then Combat.ramps[panel[key].tint]=nil end
    end
    if panel.hue then Combat.ramps[panel.hue]=nil end
    panel={slots={}}
    copy=Data.init_hero()
    reset()
    now=nil
end)
register("OnDraw",Engine.hud.draw)
register("OnKeyEvent",function(e)
    if e and e.key and Enum.EKeyEvent and e.event==Enum.EKeyEvent.EKeyEvent_KEY_UP then
        if session.keyed then session.keyed[e.key]=nil end
        if held[e.key] then held[e.key]=nil return false end
    end
    if Engine.hud.pinKey(e)==false then return false end
    if Engine.hud.panelKey(e)==false then return false end
    return comboKey(e)
end)
register("OnModifierCreate",function(u,mod)
    if not session.enabled then return end
    local id=Modifier.GetName(mod)
    Combat.controlEvent(u,mod,id,true)
    if #session.shots>0 and (id=="modifier_item_manta_phase" or id=="modifier_manta_phase"
        or id=="modifier_item_aeon_disk_buff" or id=="modifier_invulnerable"
        or id=="modifier_ghost_state" or id=="modifier_item_ethereal_blade_ethereal") then
        for i=#session.shots,1,-1 do
            if session.shots[i].target==u then table.remove(session.shots,i) end
        end
    end
    if session.checking then
        session.safe[u],session.visibility[u],frameMods[u]=nil,nil,nil
        Combat.invalidateActor(u)
    end
    if session.controlTimes then session.controlTimes[u]=nil end
    if session.estimates then
        session.estimates[u]=nil
        for _,row in pairs(session.estimates) do row[u]=nil end
    end
    if session.barriers then session.barriers[u]=nil end
    if session.checking then session.nearRows={} end
    if session.windowUnit==u then session.windowUnit=nil end
    local state=session.defenses[u]
    if state then state.at,state.scan=nil,nil end
    local lock=id=="modifier_sheepstick_debuff" and session.hexLocks[u]
    if (lock or main.pending and main.pending.effect==id or clone.pending and clone.pending.effect==id) and Modifier.GetCaster then
        local caster=Modifier.GetCaster(mod)
        if lock and caster==lock.caster and lock.expires>now then
            local ab=Modifier.GetAbility and Modifier.GetAbility(mod)
            if not ab or ab==lock.ref then lock.mod=mod end
        end
        local actor=caster and (caster==clone.ref and clone or caster==main.ref and main)
        local pending=actor and actor.pending
        if pending and pending.effect==id and (pending.target or actor.ref)==u then pending.applied=true end
    end
    if id=="modifier_illusion" then Engine.squad.spawn(u,mod)
    elseif id=="modifier_manta_phase" or id=="modifier_item_manta_phase" then
        local a=u==main.ref and main or u==clone.ref and clone
        if a then
            a.mantaPhase=true
            Engine.squad.begin(a,findItem(a,"item_manta"))
        end
    elseif id=="modifier_arc_warden_spark_wraith_thinker" then Combat.newSpark(u,mod)
    elseif FIELD_THINKER[id] then fieldCreated(u,mod)
    elseif id==SILENCE then Combat.markEvent(u,true)
    elseif id=="modifier_kill" and u==clone.ref and Data.inventory_update then Data.inventory_update(u) end
end)
register("OnModifierDestroy",function(u,mod)
    if not session.enabled then return end
    local id=Modifier.GetName(mod)
    Combat.controlEvent(u,mod,id,false)
    if session.checking then
        session.safe[u],session.visibility[u],frameMods[u]=nil,nil,nil
        Combat.invalidateActor(u)
    end
    if session.controlTimes then session.controlTimes[u]=nil end
    if session.estimates then
        session.estimates[u]=nil
        for _,row in pairs(session.estimates) do row[u]=nil end
    end
    if session.barriers then session.barriers[u]=nil end
    if session.checking then session.nearRows={} end
    if session.windowUnit==u then session.windowUnit=nil end
    if session.defenses[u] then session.defenses[u].at=nil end
    if id=="modifier_sheepstick_debuff" then
        local lock=session.hexLocks[u]
        if lock and lock.mod==mod then
            local current=alive(u) and N.GetModifier and N.GetModifier(u,id)
            if not current or current==mod then
                if session.hard[u]==lock.expires then session.hard[u]=nil end
                if session.holds[u]==lock.expires then session.holds[u]=nil end
            end
            session.hexLocks[u]=nil
        end
    elseif id==SILENCE then Combat.markEvent(u,false)
    elseif id=="modifier_arc_warden_spark_wraith_thinker" then
        local z=session.sparks[u]
        if z and (mod==z.mod or not validRef(u) or not N.GetModifier or N.GetModifier(u,id)~=z.mod) then
            session.sparks[u],session.orderedSparks=nil,nil
        end
    elseif FIELD_THINKER[id] then
        for i=#session.fields,1,-1 do
            local z=session.fields[i]
            local row=z.sources and z.sources[u]
            if row then
                if row[id]==mod then row[id]=nil end
                if not next(row) or not validRef(u) then
                    z.sources[u]=nil
                    if z.thinker==u then z.thinker=next(z.sources) end
                    if not z.thinker then table.remove(session.fields,i) end
                end
            end
        end
    end
end)
register("OnEntityHurt",function(e)
    if not session.enabled or type(e)~="table" or not e.source or not e.target then return end
    if not e.damage or e.damage>0 then Combat.noteThreat(e.source,e.target) end
    if e.target==clone.ref and (not e.damage or e.damage>0) then Combat.hitBy(e.source) end
    if e.ability then return end
    Combat.consumeImpact(session.shots,e.source,e.target,Data.curtime)
    local hits=session.hits[e.target]
    if not hits then return end
    if Combat.consumeImpact(hits,e.source,nil,Data.curtime) and e.source==clone.ref and clone.shot==e.target then
        clone.lethalUntil=nil
    end
    if #hits==0 then session.hits[e.target]=nil end
end)
register("OnProjectile",function(p)
    if not session.enabled or not p or not p.isAttack or not validRef(p.source) or not validRef(p.target) then return end
    if p.source==main.ref and main.orders.kind=="attack" and main.orders.target==p.target then main.orders.released=true end
    if p.source==main.ref then
        local period=N.GetSecondsPerAttack and N.GetSecondsPerAttack(p.source,false) or 0
        local point=N.GetAttackAnimationTime and N.GetAttackAnimationTime(p.source) or 0.3
        main.recovery=Data.curtime+math.max(0,period-point-0.09)
        main.shot,main.nextAttack=p.target,main.recovery
    end
    Combat.noteThreat(p.source,p.target)
    if p.target==clone.ref then Combat.hitBy(p.source) end
    if p.target==main.ref and main.enemies then
        for _,enemy in ipairs(main.enemies) do
            if enemy==p.source then
                main.attacker,main.attackerUntil=enemy,Data.curtime+1.15
                break
            end
        end
    end
    if (p.source==clone.ref or p.source==main.ref) and (p.target==clone.target or p.target==main.target)
        and seen(p.target) and not N.IsLaneCreep(p.target) then
        local impact=projectileArrival(p)
        if impact and impact>Data.curtime then
            local shots=session.shots
            if #shots>=16 then table.remove(shots,1) end
            shots[#shots+1]={source=p.source,target=p.target,damage=Combat.physical(p.source,p.target),land=impact}
        end
    end
    local arrival=rememberShot(p)
    if clone.ref and p.source==clone.ref and alive(p.source) and validRef(p.target) then
        local period=N.GetSecondsPerAttack and N.GetSecondsPerAttack(p.source,false) or 0
        local point=N.GetAttackAnimationTime and N.GetAttackAnimationTime(p.source) or 0.3
        if clone.orders.kind=="attack" then
            if clone.orders.target==p.target then clone.orders.released=true
            elseif clone.autofight and clone.orders.target==clone.target and Data.curtime-clone.orders.at>0.1 then
                clone.orders={}
            end
        end
        clone.lethalUntil=nil
        if clone.mode=="lane" and seen(p.target) and N.IsLaneCreep(p.target)
            and Combat.health(p.target)<=damage(clone,p.target) then
            clone.lethalUntil=arrival or math.min(projectileArrival(p) or Data.curtime+0.45,Data.curtime+3)
        end
        clone.shot,clone.nextAttack=p.target,Data.curtime+math.max(0,period-point-0.09)
    end
end)
Engine.manualOrders={}
for _,name in ipairs({"MOVE_TO_POSITION","MOVE_TO_TARGET","MOVE_TO_DIRECTION","ATTACK_MOVE","ATTACK_TARGET",
    "HOLD_POSITION","STOP","CAST_NO_TARGET","CAST_TARGET","CAST_TARGET_TREE","CAST_POSITION","DROP_ITEM"}) do
    local id=O["DOTA_UNIT_ORDER_"..name]
    if id then Engine.manualOrders[id]=true end
end
register("OnPrepareUnitOrders",function(e)
    if not session.enabled or session.issuing or not e or not Engine.manualOrders[e.order]
        or e.identifier and e.identifier~="" then return end
    local single=e.orderIssuer==(Enum.PlayerOrderIssuer and Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY or 3)
    local selected,original=e.npc and e.npc==clone.ref,e.npc and e.npc==main.ref
    if e.order==O.DOTA_UNIT_ORDER_CAST_NO_TARGET and type(e.ability)~="number" and validRef(e.ability) and itemName(e.ability)=="item_manta" then
        local source=A.GetOwner and A.GetOwner(e.ability) or e.npc
        local a=source and (source==main.ref and main or source==clone.ref and clone)
        if a and alive(source) and (A.GetCooldown(e.ability) or 0)<=0 then Engine.squad.begin(a,e.ability,true) end
    end
    if type(e.npc)=="table" and e.npc[1] then
        for _,v in ipairs(e.npc) do
            Engine.squad.release(v)
            if v==main.ref then original=true end
            if v==clone.ref then selected=true end
        end
    elseif e.npc then Engine.squad.release(e.npc) end
    if not single and Player.GetSelectedUnits and hero.player_ref then
        for _,u in pairs(Player.GetSelectedUnits(hero.player_ref) or {}) do
            Engine.squad.release(u)
            if u==clone.ref then selected=true end
            if u==main.ref then original=true end
        end
    end
    if session.taps then
        if original then session.taps.main=nil end
        if selected then session.taps.solo=nil end
    end
    if session.marker and (original and not session.marker.solo or selected and session.marker.solo) then session.marker=nil end
    if original and not session.saving then
        Combat.dropPending(main)
        main.orders,main.stopWhenIdle,main.helpOrder={},nil,nil
    end
    if session.presses then
        for i=#session.presses,1,-1 do
            local key=session.presses[i]
            if original and key=="main" or selected and key=="solo" then table.remove(session.presses,i) end
        end
    end
    if original and main.mode=="battle" and not session.saving then
        session.handoff=nil
        if not selected and not session.lock and m.readNumber(m.selection,1,6,1)<=4 and m.adaptive() and m.passCombo()
            and m.help() and clone.joined and alive(clone.ref) and main.target and main.target==clone.target then
            session.handoff={owner=clone.ref,u=clone.target,selection=m.readNumber(m.selection,1,6,1)}
        end
        session.yieldMain=true
        main.target,main.mode,main.orders,main.trace,main.volley,main.follow=nil,"manual",{},nil,nil,nil
        main.walk,main.progress,main.stopWhenIdle=nil,nil,nil
        if session.lock and not session.lock.solo then Combat.release() end
    end
    if selected or original and (main.mode=="search" or session.lock and not session.lock.solo) then
        if session.lock and (session.lock.solo and selected or not session.lock.solo and original) then
            Combat.release()
            if original then main.orders,main.trace,main.volley={},nil,nil end
        end
        if original and main.mode=="search" then
            main.cancelSearch,main.orders,main.mode=true,{},"manual"
            main.trace,session.yieldMain=nil,true
        end
        if not selected or not alive(clone.ref) then return end
        if not session.saving then Combat.dropPending(clone) end
        if clone.pin then Engine.push.setLane(clone,nil) end
        if m.rally:down() then session.rallyBlocked=true end
        clone.trace,session.deathTarget,session.handoff,session.finishEnemy=nil,nil,nil,nil
        clone.stopWhenIdle,clone.helpOrder,clone.pathFailure=nil,nil,nil
        session.auto,session.manual,session.block,session.idlePush=false,true,true,nil
        clone.manualAt,clone.returnMode,clone.rejoin=Data.curtime,nil,nil
        clone.pursuit,clone.pairUntil,clone.follow,clone.walk,clone.progress=nil,nil,nil,nil,nil
        Combat.clearResponse(clone)
        for _,z in ipairs(session.fields) do z.second=nil end
        clone.orders,clone.target,clone.volley,clone.camp={},nil,nil,nil
        clone.mode,clone.action="manual","Вручную"
    end
end)
if type(UI)=="table" then
    UI.__betterArcWarden=instance
end

report("loaded / better_arc_warden_uc")
return (function()
    if not Menu or type(Menu.Create) ~= "function" then return {} end

    local repository = "blackrisese-alt/Better-Arc-Warden"
    local filename = "Arc_Warden.lua"
    local rawURL = "https://raw.githubusercontent.com/" .. repository .. "/"
    local releaseURL = rawURL .. "main/release.txt"
    local maxScriptBytes = 2 * 1024 * 1024
    local sourceInfo = debug and debug.getinfo and debug.getinfo(1, "S")
    local gameEngine = _G.Engine
    local group = Menu.Create("Heroes", "Hero List", "Better Arc Warden", "Обновления", "GitHub Releases")
    local versionLabel = group:Label("Установлена версия " .. ARC_VERSION)
    versionLabel:ToolTip(repository)
    local autoCheck = group:Switch("Проверять при запуске", true)
    local status = group:Label("Готово к проверке")
    local notes = group:Label("Что нового")
    local checkButton, installButton, reloadButton
    local release, installed, lastNotice, request, requestDeadline, pendingReload
    local checkedOnStart = false
    local timer = os.time

    local function version(text)
        if type(text) ~= "string" or #text > 25 then return nil end
        local major, minor, patch = text:match("^v(%d+)%.(%d+)%.(%d+)$")
        if not major or #major > 7 or #minor > 7 or #patch > 7 then return nil end
        local a, b, c = tonumber(major), tonumber(minor), tonumber(patch)
        if text ~= ("v%d.%d.%d"):format(a, b, c) then return nil end
        return { a, b, c }
    end

    local current = version(ARC_VERSION)
    local function isNewer(candidate)
        for i = 1, 3 do
            if candidate[i] ~= current[i] then return candidate[i] > current[i] end
        end
        return false
    end

    local function scriptVersion(bytes)
        return bytes and bytes:match('^%-%- Better Arc Warden release\r?\nlocal ARC_VERSION = "(v[%d.]+)"\r?\n')
    end

    local function canInstall()
        return gameEngine and type(gameEngine.IsInGame) == "function" and not gameEngine.IsInGame()
    end

    local function message(text, notify)
        status:ForceLocalization(text)
        if notify and Render and type(Render.CenteredNotification) == "function" then
            Render.CenteredNotification("[Arc Warden] " .. text, 5)
        end
    end

    local function refresh()
        checkButton:Disabled(request ~= nil or installed ~= nil)
        installButton:Visible(release ~= nil and release.newer and installed == nil)
        installButton:Disabled(request ~= nil)
        reloadButton:Visible(installed ~= nil and gameEngine and type(gameEngine.ReloadScriptSystem) == "function" or false)
    end

    local function clearNotes()
        notes:Visible(false)
    end

    local function readFile(path)
        local file = io and io.open and io.open(path, "rb")
        if not file then return nil end
        local bytes = file:read(maxScriptBytes + 1)
        file:close()
        return bytes
    end

    local function targetFile()
        local src = sourceInfo and sourceInfo.source
        if type(src) == "string" and src:sub(1, 1) == "@" then
            local path = src:sub(2)
            if path:lower():match("%.lua$") and scriptVersion(readFile(path)) == ARC_VERSION then
                return path
            end
        end
        local dir = gameEngine and gameEngine.GetCheatDirectory and gameEngine.GetCheatDirectory()
        local path = "scripts/" .. filename
        if type(dir) == "string" and dir ~= "" then
            path = dir .. "/" .. path
        end
        if scriptVersion(readFile(path)) == ARC_VERSION then return path end
    end

    local function writeFile(path, bytes)
        local file = io.open(path, "wb")
        if not file then return false end
        local wrote = file:write(bytes)
        local closed = file:close()
        return wrote and closed and readFile(path) == bytes
    end

    local function replaceFile(path, before, after)
        local temporary = path .. ".update.tmp"
        local backup = path .. "." .. ARC_VERSION .. ".bak"
        local saved = readFile(backup)
        if saved and saved ~= before then return false, "Уже есть другая резервная копия этой версии" end
        if not saved and not writeFile(backup, before) then return false, "Не удалось создать резервную копию" end
        if not writeFile(temporary, after) or readFile(path) ~= before then
            os.remove(temporary)
            return false, "Не удалось подготовить запись или файл был изменён"
        end
        if os.rename(temporary, path) then return true end

        -- Windows may reject a rename over an existing destination.
        local original = path .. ".update.old"
        if readFile(original) ~= nil or not os.rename(path, original) then
            os.remove(temporary)
            return false, "Не удалось заменить Lua-файл"
        end
        if os.rename(temporary, path) then
            os.remove(original)
            return true
        end
        local restored = os.rename(original, path)
        os.remove(temporary)
        if not restored then return false, "Ошибка записи. Резервная копия: " .. backup end
        return false, "Не удалось заменить Lua-файл"
    end

    local function fetch(url, accept, timeout, done)
        if not HTTP or type(HTTP.Request) ~= "function" then
            done(nil, "HTTP недоступен в Umbrella")
            return
        end
        local token = {}
        request, requestDeadline = token, timer() + timeout + 5
        refresh()
        local function finish(response, problem)
            if request ~= token then return end
            request, requestDeadline = nil, nil
            local code = tonumber(response and response.code)
            if code == 200 and type(response.response) == "string" then
                done(response.response)
            else
                done(nil, problem or (code and "GitHub HTTP " .. code) or "GitHub не ответил")
            end
            refresh()
        end
        token.timeout = function() finish(nil, "GitHub не ответил вовремя") end
        local ok, sent = pcall(HTTP.Request, "GET", url, {
            headers = { ["User-Agent"] = "Better-Arc-Warden", ["Accept"] = accept },
        }, finish, "better_arc_warden_release")
        if not ok or sent == false then finish(nil, "Не удалось отправить запрос") end
    end

    local function check(manual)
        if request or installed then return end
        release = nil
        clearNotes()
        message("Проверяем GitHub…")
        refresh()
        fetch(releaseURL .. "?t=" .. tostring(timer()), "text/plain", 10, function(body, problem)
            if not body then
                message(problem, manual)
                return
            end
            local tag, changelog = body:match("^(v[%d.]+)\r?\n(.*)$")
            local parts = version(tag)
            if not parts then
                message("Некорректный релиз GitHub", manual)
                return
            end
            if #changelog > 8000 then changelog = "Полный список изменений доступен в GitHub Releases." end
            changelog = changelog:gsub("\r\n", "\n"):gsub("[%z\1-\8\11-\31\127]", "")
            if changelog:match("^%s*$") then changelog = "Описание релиза отсутствует." end
            notes:ForceLocalization("Что нового в " .. tag .. "  ⓘ")
            notes:ToolTip(changelog)
            notes:Visible(true)
            release = { tag = tag, newer = isNewer(parts) }
            if release.newer then
                message("Доступна " .. tag, manual or lastNotice ~= tag)
                lastNotice = tag
            else
                message("Установлена актуальная версия", manual)
            end
        end)
    end

    local function install()
        if request or installed or not release or not release.newer then return end
        if not canInstall() then
            message("Установка доступна в главном меню Dota", true)
            return
        end
        if not io or type(io.open) ~= "function" or type(os.rename) ~= "function" or type(os.remove) ~= "function" then
            message("Запись файлов недоступна в Umbrella", true)
            return
        end
        local path = targetFile()
        local before = path and readFile(path)
        if not before or #before > maxScriptBytes then
            message("Lua-файл для обновления не найден", true)
            return
        end
        local tag = release.tag
        message("Загружаем " .. tag .. "…")
        fetch(rawURL .. tag .. "/" .. filename, "text/plain", 25, function(body, problem)
            if not body then
                message(problem, true)
                return
            end
            if #body > maxScriptBytes or scriptVersion(body) ~= tag then
                message("Версия скачанного Lua-файла не совпадает с релизом", true)
                return
            end
            local ok, chunk = pcall(load, body, "@" .. filename, "t", {})
            if not ok or type(chunk) ~= "function" then
                message("Скачанный Lua-файл не прошёл проверку синтаксиса", true)
                return
            end
            if not canInstall() then
                message("Повторите установку после выхода из матча", true)
                return
            end
            local wrote, reason = replaceFile(path, before, body)
            if not wrote then
                message(reason, true)
                return
            end
            installed = tag
            message(tag .. " установлена. Перезагрузите скрипты", true)
        end)
    end

    checkButton = group:Button("Проверить обновления", function()
        checkedOnStart = true
        check(true)
    end)
    installButton = group:Button("Установить обновление", install)
    reloadButton = group:Button("Перезагрузить скрипты", function()
        if canInstall() then
            pendingReload = true
        else
            message("Перезагрузка доступна в главном меню Dota", true)
        end
    end)
    clearNotes()
    refresh()

    return {
        OnUpdateEx = function()
            if request and timer() >= requestDeadline then request.timeout() end
            if pendingReload then
                pendingReload = false
                if canInstall() then gameEngine.ReloadScriptSystem() end
            end
            if not checkedOnStart then
                checkedOnStart = true
                if autoCheck:Get() then check(false) end
            end
        end,
    }
end)()
