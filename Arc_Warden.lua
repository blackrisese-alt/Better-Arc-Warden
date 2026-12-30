-- ╭────────────  BETTER ARC WARDEN  ────────────╮
-- │         uczone.gitbook.io/api-v2.0/         │
-- │               t.me/Script1ngo               │
-- ╰─────────────────────────────────────────────╯

local UI,Data,R=NEW_UI_LIB,LIB_HEROES_DATA,LIB_RENDER
local HERO="npc_dota_hero_arc_warden"
local function report(message)
    if log then log("[Better Arc Warden 42] "..tostring(message)) elseif Log then Log.Write("[Better Arc Warden 42] "..tostring(message)) end
end
if not (UI and Data and CallbacksManager) then report("Missing NEW_UI_LIB, LIB_HEROES_DATA or CallbacksManager") return {} end
local E,N,A=Entity,NPC,Ability
local O,FOE,ALLY=Enum.UnitOrder,Enum.TeamType.TEAM_ENEMY,Enum.TeamType.TEAM_FRIEND
local Q,W,F,D="arc_warden_flux","arc_warden_magnetic_field","arc_warden_spark_wraith","arc_warden_tempest_double"
local PIKE,THORN="item_hurricane_pike","item_bloodthorn"
local SILENCE="modifier_bloodthorn_debuff"
local pos,has=E.GetAbsOrigin,N.HasModifier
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
local doublePage=root:create("Двойник")
local pushPage=root:create("Пуш")
local controls=page:create("Управление")
m.on=controls:switch("Включить",false,texture(D),"Сборка 42. Автоматизация игры может привести к блокировке аккаунта.")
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
local targeting=section(page,"Цель и комбо")
m.selection=targeting:combo("Цель комбо",{"Свободная","Минимум HP","В радиусе курсора","По ситуации","Захват","Фиксированный фокус"},1,"",
    "Захват переключает врагов повторным нажатием. Фиксированный фокус держит одного врага до отпускания клавиши. Приоритет у цели под курсором."):link_to_ui_disable_condition(m.on)
m.comboRange=targeting:slider("Дальность поиска",2100,24000,8000,nil,"","Дальность поиска при нажатии комбо. В режимах с курсором врага под мышью можно выбрать и за пределами этой дальности."):visible_condition(function()
    return m.selection()~=3
end):link_to_ui_disable_condition(m.on)
m.cursorRadius=targeting:slider("Радиус курсора",100,1200,350,nil,""):visible_condition(function()
    return m.selection()==3 or m.selection()==5 or m.selection()==6
end):link_to_ui_disable_condition(m.on)
m.unlock=targeting:bind("Сброс захвата",nil,"","Снять фокус. Ручной приказ герою также отключает его комбо."):visible_condition(function()
    return m.selection()==5 or m.selection()==6
end):link_to_ui_disable_condition(m.on)
m.help=targeting:switch("Подключать двойника",true,texture(D),"Общее комбо управляет обоими героями.")
m.blade=targeting:switch("Бить в Blade Mail",false,texture("item_blade_mail"),
    "Продолжать бой, пока противник отражает урон."):link_to_ui_disable_condition(m.on)
local function profile(parent,title)
    local group=section(parent,title)
    local p={}
    p.spells=group:multiselectable("Способности",choices({Q,F,W}),true,"","Перетащите иконки для изменения порядка. Поле защищает от дальних атак.")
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
m.returnDelay=behavior:slider("Время возврата",1,10,5,"%d с","","Отсчёт идёт от последней команды двойнику. Приказ только герою не сбрасывает таймер."):visible_condition(function()
    return m.returnEscort()
end)
m.guard=behavior:switch("Автокомбо при сопровождении",true,texture(D),
    "Атаковать врага рядом с героем. Радиус можно изменить в шестерёнке."):visible_condition(function()
    return m.idle()==1 or m.returnEscort()
end):link_to_ui_disable_condition(m.on)
m.guardRadius=m.guard:slider("Радиус вокруг героя",300,1600,900,"%d","")
m.escortFarm=behavior:switch("Лес при сопровождении",true,"",
    "Фармить ближайшие лагеря, пока рядом нет противников."):visible_condition(function()
    return m.idle()==1 or m.returnEscort()
end):link_to_ui_disable_condition(m.on)
m.escortRadius=m.escortFarm:slider("Радиус фарма от героя",400,1700,1200,"%d","")
m.afterDeath=behavior:combo("После смерти героя",{"Продолжить бой и пушить","Автопуш","Как обычно"},1,texture("item_sheepstick"),
    "После гибели героя общая клавиша комбо управляет двойником.")
m.keepBattle=behavior:switch("Закончить бой после возрождения",true,texture(THORN),"До трёх секунд удерживать текущую цель рядом с двойником после возрождения героя. Только при продолжении боя после смерти.")
m.kite=behavior:switch("Шаг после выстрела",true,"","После выстрела держать дистанцию или догонять цель.")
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
local tactics=section(page,"Бой и предметы")
m.adaptive=tactics:switch("Adaptive Combo",true,texture(THORN),
    "Герой и двойник учитывают видимые предметы и защиту цели. При выключении действует обычное комбо.")
m.returnSpark=m.adaptive:switch("Встречать после изгнания",true,texture(F),"Держать выбранную цель во время Eul, Astral или Disruption. Поставить искру к выходу, если видны цель и таймер.")
m.exitSpread=m.adaptive:switch("Перекрыть выход",true,texture(F),"После Eul, Astral и Disruption одна искра в центре, вторая немного дальше по пути отхода. Обе зоны накрывают точку возвращения."):visible_condition(function() return m.returnSpark() end)
m.sustained=m.adaptive:switch("Стабильный фокус",true,texture(Q),"В режиме «По ситуации» не менять цель из-за малой разницы в дистанции. Добивание и прерывание важнее.")
m.pairShot=m.adaptive:switch("Парное добивание",true,texture(D),"Если двух ближайших выстрелов хватает для убийства, сохранить предметы и атаковать вместе.")
m.spread=m.adaptive:switch("Развести Спарки",true,texture(F),"Двумя искрами накрывать текущий путь и выход из зоны. При контроле разрешить обе в одну точку.")
m.timedSpark=m.adaptive:switch("Искра под конец BKB",true,texture(F),"Заранее поставить Spark Wraith, если известно время окончания защиты. Сопоставляет задержку активации и время BKB.")
m.sideControl=m.adaptive:switch("Сбить второй каст",true,texture("item_sheepstick"),"В общем комбо двойник может прервать другого врага Хексом, пока основная цель под контролем. Захват и режимы с курсором это запрещают.")
m.fogSpark=m.adaptive:switch("Искра в туман",false,texture(F),"Удерживайте комбо. Если бегущая цель пропала, один из двух героев поставит Spark по последнему курсу. Не расходует запас маны и не дублирует ловушку.")
m.tpHex=m.adaptive:switch("Сбивать телепорт",true,texture("item_sheepstick"),"В бою прервать ТП текущей цели доступным Hex, даже если на ней уже есть безмолвие или корни. Учитывает время поворота и защиты.")
m.passCombo=m.adaptive:switch("Передать комбо двойнику",true,texture(D),"Если во время общего комбо вы вручную двигаете только героя, двойник продолжит бить прежнюю цель до отпускания клавиши. Захват и фиксированный фокус отменяются как обычно.")
m.probe=m.adaptive:switch("Выманивать развеивание",true,texture(Q),
    "Если у врага готова Manta или Satanic, а Hex недоступен, сначала дать Flux. Не задерживает прерывание каста.")
m.reapply=m.adaptive:switch("Вернуть контроль",true,texture("item_sheepstick"),
    "После снятия Bloodthorn сразу проверить Hex и повторное безмолвие. Вторая копия предмета не продлевает первую.")
m.fieldMode=tactics:combo("Magnetic Field",{"Авто","По очереди","С перекрытием"},1,texture(W),
    "Авто закрывает обоих. По очереди продлевает защиту. С перекрытием ставит два купола на основного героя.")
m.fieldLead=tactics:switch("Купол в погоне",true,texture(W),
    "Смещать поле вперёд по пути атаки. Если враг прыгает или выходит из досягаемости до выстрела, сохранить купол до сближения.")
m.fastField=tactics:switch("Ранний купол",true,texture(W),
    "Ставить поле сразу после быстрого контроля, до Spark и предметов на урон. Не прерывать начатый выстрел. При выключении сохраняется порядок способностей.")
m.aidField=m.fastField:switch("Купол от двойника",true,texture(W),
    "В общем комбо двойник может поставить поле вперёд на пути героя, если сам отстал, а герой уже атакует или занят прокастом.")
m.predictMove=tactics:switch("Перехват с Blink и Pike",true,texture(PIKE),
    "Считать точку сближения по движению врага. Для Pike сначала повернуться. Если враг сам подходит, сохранить предмет.")
m.recenter=tactics:switch("Вернуться под купола",true,texture(W),
    "В общем комбо поправить позицию героя при небольшом выходе из перекрытия. Только пока цель остаётся в радиусе атаки."):visible_condition(function() return m.fieldMode()==3 end)
m.sparkLead=tactics:slider("Упреждение Spark Wraith",0,100,65,"%d%%",texture(F))
m.quick=tactics:switch("Быстрые предметы",true,texture("item_sheepstick"),
    "Применять Hex и Abyssal в начале боя.")
m.burst=tactics:switch("Hex и Bloodthorn сразу",true,texture(THORN),
    "Дать оба эффекта сразу. Повторный Bloodthorn дождётся окончания первого.")
m.chain=tactics:switch("Контроль по очереди",true,texture("item_sheepstick"),
    "Не тратить второй контроль, пока действует первый.")
m.link=tactics:switch("Сбивать Linken’s через Flux",true,texture(Q),
    "Добавьте Flux в способности и в список сбивания Linken’s.")
m.ethereal=tactics:switch("Ethereal перед Дагоном",true,texture("item_ethereal_blade"),
    "Сначала ослабить цель с помощью Ethereal Blade, затем применить Dagon.")
m.finish=tactics:switch("Добивать Дагоном",true,texture("item_dagon_5"),"В бою сначала проверить смертельный магический урон.")
m.images=tactics:switch("Иллюзии Manta",true,texture("item_manta"),
    "Иллюзии атакуют вместе с героем или помогают пушить.")
m.split=m.images:switch("Свободные иллюзии",true,texture("item_manta"),"Когда нет боевой цели, отправлять иллюзии на ближайшую волну или в лес. При ручном управлении не вмешиваться.")
m.siegeSplit=m.images:switch("Разделить осаду",true,texture("item_manta"),"Одна иллюзия помогает с постройкой, вторая забирает волну рядом. При малом здоровье здания обе его добивают.")
m.interceptImage=m.images:switch("Заход с двух сторон",true,texture("item_manta"),"Иллюзии расходятся при погоне и сразу бьют на дистанции атаки.")
m.continueImages=m.images:switch("Продолжить пуш",true,texture(D),"Оставить иллюзии на линии после дальнего ТП или исчезновения двойника. Требует «Свободные иллюзии».")
local route=section(pushPage,"Маршрут")
m.lane=route:combo("Куда идти",{"Прямой пуш","Свободная линия","Защита базы"},1,"","Без ожидания крипов. Защита базы выбирает вражескую волну ближе к своему фонтану.")
m.pin=route:bind("Закрепить линию",nil,"","Во время автопуша нажмите над нужной линией. Повторное нажатие над той же линией отменит выбор. Действует до конца жизни двойника.")
m.travel=route:switch("Переброска с Travel",true,texture("item_travel_boots"),"Выберите линию и точку высадки. Без Travel можно использовать свиток двойника на союзную башню.")
m.joinTP=m.travel:switch("ТП к комбо",false,texture("item_tpscroll"),"Только по клавише комбо или захвату. Двойник полетит к союзной башне, а с Travel ещё и к крипу. Нужны выигрыш во времени и достаточно жизни после ТП.")
m.tpGain=m.joinTP:slider("Минимальный выигрыш",1,7,2,"%d с","")
m.radar=m.travel:switch("Радар высадки",true,texture("item_tpscroll"),"Пропускать точки, к которым за время ТП успеет подойти видимый враг. При перелёте в комбо выбранная цель не считается подкреплением.")
m.rallyTP=m.travel:switch("ТП к герою",false,texture(D),"По клавише «К герою» разрешить ТП на безопасную союзную башню, если так быстрее. Соблюдает настройку свитка и запас маны.")
m.relief=m.travel:switch("Защита своей базы",true,texture("item_tpscroll"),"При выборе ТП «Авто» перебросить двойника к своей башне у базы, если её атакует волна. Не прерывает бой с героем и осаду. В режиме «Свободная линия» отключено.")
m.scroll=m.travel:switch("Свиток без Travel",true,texture("item_tpscroll"),"Если у двойника готов обычный свиток, лететь только к союзным башням. Выбор линии и курсор сохраняются.")
m.tpMode=m.travel:combo("Куда телепортироваться",{"Авто","По курсору","Верхняя линия","Центральная линия","Нижняя линия","Свободная линия"},1,texture("item_tpscroll"),
    "Выберите линию или укажите точку курсором. На свободной линии учитываются волны и видимые враги.")
m.landing=m.travel:combo("Цель высадки",{"Дальше по линии","Ближе к волне","Сначала башня"},1,texture("item_travel_boots"),
    "Куда лететь на выбранной линии. Если цель недоступна, двойник проверит следующую."):visible_condition(function() return m.travel() and m.tpMode()>=3 end)
m.tpRadius=m.travel:slider("Радиус поиска у курсора",250,2500,1000,"%d",""):visible_condition(function() return m.travel() and m.tpMode()==2 end)
m.blinkPush=route:switch("Blink на пуше",true,texture("item_blink"),
    "Ускоряет выход к волне и движение по линии. Не прыгает под вышку или к видимым врагам.")
m.forest=route:switch("Лес по пути",true,"","Фармить лагеря по пути. Ближайшая волна важнее.")
m.extra=m.forest:slider("Дополнительный путь",150,1800,950,nil,"")
m.fight=route:switch("Драться один на один",true,"","Герой важнее крипов. У волны искать врага до 1650 ед. Если не удаётся сблизиться, вернуться к пушу.")
m.retaliate=behavior:switch("Ответ на атаку",true,texture(Q),"Отвечать нападающему при сопровождении, пуше и в свободном режиме. Комбо, спасение и ручной приказ важнее.")
m.weakAttacker=m.retaliate:switch("Приоритет добивания на пуше",true,texture(THORN),"Из нападающих выбирать того, кого быстрее убить с учётом здоровья, брони и расстояния.")
m.retaliateRange=m.retaliate:slider("Дальность ответа",500,1650,1200,nil,"")
m.group=route:switch("Бой против двоих",true,texture(THORN),"На пуше драться против двух и более врагов с учётом их брони, урона, дистанции, контроля и помощи основного героя. Учитывает приближение видимых подкреплений. Ручное комбо важнее.")
local farm=section(pushPage,"Крипы и здания")
m.clear=farm:multiselectable("Фарм и осада",choices({F,W,"item_hand_of_midas","item_manta","item_demonicon","item_shivas_guard","item_mjollnir"}),true,"","Выберите предметы и способности для пуша. Mjollnir даёт щит союзному крипу после гибели героя или перед исчезновением двойника.")
m.waveManta=farm:switch("Manta на волну",true,texture("item_manta"),
    "Создать иллюзии перед зачисткой, если нет героев рядом и хватает маны. Добивание важнее."):visible_condition(function() return m.clear("item_manta") and m.double.manta()~=2 and m.double.manta()~=4 end)
m.waveSize=m.waveManta:slider("Крипов для Manta",2,6,3,"%d",texture("item_manta"))
m.siegeManta=farm:switch("Manta на осаду",true,texture("item_manta"),"Использовать против доступных зданий. Учитывает запас маны, приближение врагов и время жизни."):visible_condition(function() return m.clear("item_manta") and m.double.manta()~=2 and m.double.manta()~=4 end)
m.reserve=farm:slider("Запас маны для боя",0,450,100,nil,"")
m.flexMana=farm:switch("Мана на перехват",true,texture(Q),"При близком враге оставить ману на Flux и контроль. Для быстрого прокаста учитывает сумму расхода Hex и Bloodthorn. Указанный вручную запас остаётся нижней границей.")
m.guardCreep=farm:switch("Щит под башней",false,texture("item_mjollnir"),"При осаде применить выбранный в фарме Mjollnir на союзного крипа, которого бьёт башня. Не тратить на добиваемого крипа или почти разрушенную башню.")
m.siege=farm:switch("Ломать строения",true,"","Бить открытый трон с дистанции. При укреплении или бэкдоре держать позицию и бить доступных крипов.")
m.finishTower=m.siege:switch("Добить строение",true,"","При приоритете «Баланс» закончить осаду, если достаточно одного удара по зданию. Бой с героем важнее.")
m.priority=m.siege:combo("Приоритет пуша",{"Баланс","Сначала строения","Сначала волна"},1,"","В балансе сначала добить крипа одним ударом, затем бить здание.")
m.shots=farm:switch("Учитывать летящие атаки",true,"","Учитывать летящий урон по волне и строениям. Сохранять Manta, если цель уже добивают, и выбирать следующую цель.")
local view=section(page,"Интерфейс")
m.zones=view:switch("Радиусы и время",true,texture(F),"Остаток времени виден на полоске или на контуре. При наведении видны границы будущей зоны.")
m.stackZones=m.zones:switch("Группировать искры",true,texture(F),"Показывать число искр и ближайший таймер. Почти совпадающие контуры одного героя объединяются.")
m.ringStyle=m.zones:combo("Стиль радиусов",{"Fade","Сияние","Тонкий"},1,texture(F),"Fade сочетает перелив цвета и шкалу времени. У Сияния два движущихся блика. У Тонкого яркая дуга показывает остаток времени.")
m.wraiths=m.zones:switch("Границы Spark Wraith",true,texture(F),"До активации показан обратный отсчёт. После активации видно оставшееся время жизни.")
m.domes=m.zones:switch("Границы Magnetic Field",true,texture(W),"Время действия каждого купола и граница его эффекта.")
m.runes=m.zones:switch("Радиус притяжения рун",true,texture(W),"Внешний круг показывает дальность притяжения от центра купола.")
m.zoneCD=m.zones:switch("Перезарядка у зоны",true,texture(D),"Рядом с таймером видна перезарядка способности у того, кто её применил.")
m.previewZone=m.zones:switch("При наведении",true,"","Показывать область под курсором при выборе способности.")
m.debug=view:switch("Диагностика",false,"","Показывает действия и время расчёта. Записывает нажатие комбо, цель и подтверждения кастов в debug.log.")
m.hud=view:switch("Статус над клоном",true,"","Действие и время двойника. В бою видны цель, её здоровье и расстояние. Красная полоса предупреждает о последних секундах.")
m.offset=m.hud:slider("Высота",15,95,43,nil,"")
m.scale=view:slider("Размер",75,150,100,"%d%%","","Надписи над героями, радиусы и метки на карте. У панели отдельный масштаб.")
m.bar=view:switch("Панель двойника",true,texture(D),"Зажмите ЛКМ на верхней строке панели и перетащите её. Положение сохранится после отпускания кнопки.")
m.compare=m.bar:combo("Второй ряд",{"Выключен","При наведении","В бою","Всегда"},2,texture(D),"Под предметами двойника показать готовность таких же предметов героя. При показе способностей сравниваются Q, W и E.")
m.timeline=m.bar:switch("Шкала контроля",true,texture(THORN),"Когда Hex и Bloodthorn действуют одновременно, у каждого своя иконка, шкала и таймер. Последние полсекунды подсвечены золотым.")
m.statusStrip=m.bar:switch("Контроль цели",true,texture(THORN),"Показывать оставшееся время Hex или Bloodthorn рядом с именем видимой цели.")
m.imageCount=m.bar:switch("Счётчик иллюзий",true,texture("item_manta"),"Число активных иллюзий двойника под управлением скрипта.")
m.preview=m.bar:switch("Показывать до призыва",true,texture(D),"До появления двойника показывает готовность ульта и предметы героя. При пустом инвентаре видны способности.")
m.spellPanel=m.bar:switch("Способности вместо предметов",false,texture(W),"Показывать Flux, Magnetic Field, Spark Wraith и готовность призыва даже при заполненном инвентаре.")
m.finishCD=m.bar:switch("Точные перезарядки",true,texture("item_blink"),"В последнюю секунду показывать десятые доли. Синий индикатор означает нехватку маны.")
local style=section(page,"Оформление HUD")
m.panelSize=style:slider("Размер HUD",65,180,100,"%d%%","","Меняет только панель, второй ряд и ленту кастов. Перетаскивайте за верхнюю строку.")
m.palette=style:combo("Цвет HUD",{"Лёд","Фиолетовый","Красный","Бирюзовый","Розовый","Графит","Свой RGB"},1,texture(W),"Оттенок подложки и бликов. Сигнальные цвета здоровья, контроля и перезарядок сохраняются.")
local function channel(label,value)
    return style:slider(label,0,255,value,"%d",""):visible_condition(function() return m.palette()==7 end)
end
m.red=channel("Красный канал",151)
m.green=channel("Зелёный канал",74)
m.blue=channel("Синий канал",247)
m.transparency=style:slider("Прозрачность фона",0,100,26,"%d%%","","0% — сплошной фон. 100% — только содержимое. Текст и иконки сохраняют яркость.")
m.glass=style:switch("Жидкое стекло",true,texture(W),"Переливы цвета, свет по краям и отражения в панели и метках. Отключите для однотонной подложки.")
m.sheen=style:slider("Яркость бликов",0,100,67,"%d%%",""):visible_condition(function() return m.glass() end)
m.ribbon=m.bar:switch("Лента кастов",false,texture(D),"Показывать на панели до четырёх подтверждённых применений героя и двойника за последние пять секунд.")
m.glint=m.glass:switch("Движение света",true,"","Блик плавно следует за курсором. Подсветка предмета отмечает подтверждённое применение.")
m.x=m.bar:slider("По горизонтали",10,90,74,"%d%%","")
m.y=m.bar:slider("По вертикали",6,92,80,"%d%%","")
local function positionSetting(name)
    local setting=m.bar:slider(name,-1,100000,-1)
    setting:visible_condition(function() return false end)
    return setting
end
m.dragX=positionSetting("HUD X")
m.dragY=positionSetting("HUD Y")
if not Data.script_is_relevant(HERO) then return {} end

local hero,focus,rules,breaker,items,summons
local copy,session,main,clone,now
local panel={slots={}}
local Combat={}
local Engine={duo={},push={},squad={},hud={}}
function Combat.helping(a)
    return session.saving and (a==main or not session.escape or not session.escape.free)
end
local function actor(unit,profile)
    return {unit=unit,profile=profile,action="Готов",orders={},retry={}}
end
local held={}
local function reset()
    held={}
    panel.otherSession,panel.otherHero,panel.otherSlots=nil,nil,nil
    session={owner=hero.ref,shots={},sparks={},casts={},images={},births={},fields={},marks={},defenses={},ethereal={},holds={},hard={},links={},hits={},skipped={},auto=false,notices={}}
    main,clone=actor(hero,m.hero),actor(copy,m.double)
end
local function connect()
    local unused,timers
    hero,focus,rules,unused,timers,breaker,items,summons=Data.get(nil,m.hero.items.linkbreaker_items(),m.hero.items,nil,HERO)
    copy=Data.init_hero()
    reset()
    if breaker.timer_for_items then
        breaker.timer_for_items[Q]={projectile_speed=0,cast_animation_time=0.3}
        breaker.is_ability[Q]=true
        local list=breaker.items_to_break_mirror_shield
        local found=false
        for _,id in ipairs(list) do if id==Q then found=true end end
        if not found then list[#list+1]=Q end
    end
    if items.custom_condition then
        items.custom_condition.item_black_king_bar=function()
            local owner=rules.override_my_data or hero
            local min=(owner==copy and m.double or m.hero).bkb()
            local a=owner==copy and clone or main
            return min==0 or (a.closeEnemies or 0)>=min
        end
        items.custom_condition.item_mask_of_madness=function()
            local owner=rules.override_my_data or hero
            for _,id in ipairs((owner==copy and m.double or m.hero).spells()) do
                local spell=owner.ability_by_name[id]
                if spell and A.CanBeExecuted(spell)==-1 and rules.can_cast_ability(owner) then return false end
            end
            return true
        end
    end
end
connect()
Data.add_func_to_reload_variables(connect)
local function alive(u)
    return u and (not Entities.Contains or Entities.Contains(u)) and E.IsAlive(u)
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
local function hp(u) return 100*E.GetHealth(u)/math.max(1,E.GetMaxHealth(u)) end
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
                if any then return true end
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
                if any then return true end
                found[v]=true
                list[#list+1]=v
            end
        end
    end
    return list or false
end
local function discover()
    local ult=hero.ability_by_name[D]
    local u=alive(clone.ref) and clone.ref or ult and CustomEntities.GetTempestDouble(ult)
    if not alive(u) or u==hero.ref then
        if clone.ref and not alive(clone.ref) then
            session.auto=false
            session.deathTarget,session.fightUntil=nil,nil
            copy=Data.init_hero()
            clone=actor(copy,m.double)
        end
        if not alive(clone.ref) then return false end
    elseif clone.ref~=u then
        session.manual,session.block,session.paused,session.idlePush=nil,nil,nil,nil
        if clone.ref then
            session.deathTarget,session.fightUntil,session.finishEnemy,session.handoff=nil,nil,nil,nil
            copy=Data.init_hero()
        end
        copy:init(u)
        clone=actor(copy,m.double)
        clone.ref=u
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
            local ok,t=pcall(helper.GetRemainingTime,helper,mod)
            if ok and valid(t) then return t end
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
    a.ref,a.pos,a.range=x.ref,x.pos,x:attack_range()
    local observe=a==clone and (m.fight() or m.group() or m.waveManta() or m.siegeManta()) and (session.auto or session.idlePush or m.idle()==2 or not alive(hero.ref))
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
    a.hit=a.lastHP and E.GetHealth(a.ref)<a.lastHP
    a.lastHP=E.GetHealth(a.ref)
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
function Combat.canAttack(src,u)
    if type(rules.can_attack)=="function" then return rules.can_attack(src,u) end
    if not alive(src) or not seen(u) or E.IsSameTeam(src,u) or N.IsWaitingToSpawn(u)
        or N.IsDisarmed and N.IsDisarmed(src) or N.IsStunned and N.IsStunned(src)
        or N.IsAttackImmune and N.IsAttackImmune(u) or N.IsInvulnerable and N.IsInvulnerable(u)
        or Combat.state(src,"MODIFIER_STATE_DISARMED") or Combat.state(src,"MODIFIER_STATE_STUNNED")
        or Combat.state(src,"MODIFIER_STATE_OUT_OF_GAME") or Combat.state(u,"MODIFIER_STATE_OUT_OF_GAME")
        or Combat.state(u,"MODIFIER_STATE_ATTACK_IMMUNE") or Combat.state(u,"MODIFIER_STATE_INVULNERABLE")
        or Combat.state(u,"MODIFIER_STATE_UNTARGETABLE") or has(u,"modifier_invulnerable")
        or has(u,"modifier_ghost_state") or has(u,"modifier_item_ethereal_blade_ethereal") then return false end
    local r=src==main.ref and main.range or src==clone.ref and clone.range
    if not r and rules.get_attack_range then r=rules.get_attack_range(src) end
    if not r and N.GetAttackRange then
        r=(N.GetAttackRange(src) or 0)+(N.GetAttackRangeBonus and N.GetAttackRangeBonus(src) or 0)
    end
    return pos(src):Distance2D(pos(u))<=(r and r>0 and r or 625)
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
    if a.lookedAt~=now or a.lookupRef~=a.ref then
        a.lookedAt,a.lookupRef,a.lookup=now,a.ref,{}
    end
    local old=a.lookup[id]
    if old~=nil then return old or nil end
    local ref=a.unit:item(id,true)
    if not validRef(ref) and N.GetItem and (id=="item_manta" or id==PIKE or Combat.blinks[id]) then
        ref=N.GetItem(a.ref,id,true)
    end
    if validRef(ref) then a.lookup[id]=ref return ref end
    if a.slotTime~=now or a.slotOwner~=a.ref then
        a.slotOwner=a.ref
        a.slotTime,a.slotMap=now,{}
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
    if not validRef(ab) or now<(a.retry[ab] or -math.huge) then return false end
    if not a.execReady or a.execFrame~=session.frameTick then
        a.execFrame,a.execReady=session.frameTick,{}
    end
    local ready=a.execReady[ab]
    if ready==nil then
        ready=A.CanBeExecuted(ab)==-1 and not Combat.inFlight(ab) and not A.IsInAbilityPhase(ab)
        a.execReady[ab]=ready
    end
    if not ready then return false end
    local mana=a.unit.mana
    if type(mana)=="number" and A.GetManaCost and (A.GetManaCost(ab) or 0)>mana then return false end
    return true
end
local function ready(a,id)
    local x=a.unit
    local item=findItem(a,id)
    if Combat.executable(a,item) and rules.can_cast_item(x) then return item end
end
local function spell(a,id)
    local ab=a.unit.ability_by_name[id]
    if Combat.executable(a,ab) and rules.can_cast_ability(a.unit) then return Data.init_ability(ab) end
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
        if n and n>0 then return n end
    end
    return A.GetCurrentCharges and A.GetCurrentCharges(ab) or 0
end
function Combat.history(a,what)
    local dev=session.telemetry
    if not dev then return end
    local list=dev.history
    if #list==5 then table.remove(list,1) end
    list[#list+1]={at=now,text=(a==main and "Герой  " or "Клон  ")..what}
end
function Combat.retryItem(a,ab)
    if session.telemetry then
        session.telemetry.retries=session.telemetry.retries+1
        Combat.history(a,"Повтор  "..(itemName(ab) or "предмет"))
    end
    if a.failedItem==ab and now-a.failedAt<1 then a.failCount=a.failCount+1 else a.failCount=1 end
    a.failedItem,a.failedAt=ab,now
    a.retry[ab]=now+math.min(0.45,math.max(0.06,delayOut()*2+0.02)*math.min(5,a.failCount))
end
Combat.effects={
    item_sheepstick="modifier_sheepstick_debuff",item_bloodthorn=SILENCE,
    item_orchid="modifier_orchid_malevolence_debuff",item_rod_of_atos="modifier_rod_of_atos_debuff",
    item_black_king_bar="modifier_black_king_bar_immune",item_satanic="modifier_item_satanic_unholy"
}
function Combat.faceTime(a,p)
    if not N.GetTimeToFacePosition then return 0 end
    if a.faceTick~=session.frameTick or a.faceX~=p.x or a.faceY~=p.y or a.faceZ~=p.z then
        a.faceTick,a.faceX,a.faceY,a.faceZ=session.frameTick,p.x,p.y,p.z
        a.turnDelay=N.GetTimeToFacePosition(a.ref,p) or 0
    end
    return a.turnDelay or 0
end
function Combat.castWindow(a,ab,point,destination)
    local turn=destination and Combat.faceTime(a,destination) or 0
    local net=math.max(0.048,math.min(0.34,2*delayOut()+0.018))
    local cast=point or A.GetCastPoint(ab) or 0
    return net+math.max(0,math.min(0.4,turn))+math.max(0,math.min(1.2,cast))
end
function Combat.recover(a,ab,u,delay)
    if not u or u~=a.target or not seen(u) or E.IsSameTeam(u,a.ref) then return false end
    a.altCast=a.altCast or {}
    a.altCast[ab]={target=u,expires=now+(delay and 0.30 or 0.65)}
    a.retry[ab]=delay and now+math.max(0.045,math.min(0.1,delayOut()+0.015)) or nil
    if session.telemetry then
        Combat.history(a,"Повтор приказа")
        report((a==main and "main" or "double").." retry "..tostring(itemName(ab))..(delay and " declined" or " unconfirmed"))
    end
    return true
end
function Combat.cancelCast(a,p)
    if p.hold and session.holds[p.target]==p.hold then
        session.holds[p.target]=nil
        if session.hard[p.target]==p.hold then session.hard[p.target]=nil end
    end
    if p.gift and a.given then a.given[p.gift]=nil end
    if p.mark and session.marks[p.target]==p.mark then session.marks[p.target]=nil end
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
    if p.item==PIKE and a.volley and a.volley.target==p.target and not a.volley.confirmed then
        a.volley=nil
        if session.pushed==p.target then session.pushed,session.pushEnd=nil,nil end
    end
    if p.item=="item_manta" then
        local w=session.casts[a.ref]
        if w and w.count==0 and w.at<=p.sent then session.casts[a.ref]=nil end
    end
    if not validRef(p.ref) then return end
    if not p.direct and not p.phase and not p.origin and Combat.recover(a,p.ref,p.routeTarget) then return end
    if p.item then Combat.retryItem(a,p.ref)
    else
        a.retry[p.ref]=now+math.max(0.075,math.min(0.25,2*delayOut()))
        Combat.history(a,"Повтор  "..(itemName(p.ref) or "способность"))
    end
end
function Engine.hud.record(a,id)
    if not id or not m.bar() or not m.ribbon() then return end
    local h=session.ribbon or {}
    if #h==4 then table.remove(h,1) end
    h[#h+1]={id=id,at=now,double=a==clone}
    session.ribbon=h
end
local function busy(a)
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
    for _,ab in pairs(a.unit.ability_by_name) do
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
            a.waveCheck,a.localUnits,a.nextCamp,a.landings,a.trackGoal=nil,nil,nil,nil,nil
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
            p.applied=a.pos:Distance2D(p.origin)>100 and (not p.landing or a.pos:Distance2D(p.landing)<155)
            if not p.applied and now<p.untilTime then return true end
            if not p.applied then
                a.landedFor,a.landUntil=nil,nil
                if session.jump and session.jump.owner==a.ref then session.jump=nil end
            elseif a.landedFor then a.landUntil=now+0.85 end
        end
        if validRef(p.ref) then
            if A.IsInAbilityPhase(p.ref) then p.phase=true return true end
            local spent=p.charges and p.charges>0 and Combat.charges(p.ref)<p.charges
            if (p.item or p.spell) and p.sent and not p.origin and not p.applied and A.SecondsSinceLastUse then
                local age=A.SecondsSinceLastUse(p.ref)
                if type(age)=="number" and age>=0 and age<=now-p.sent+0.012
                    and (not p.previousUse or p.previousUse<0 or age<p.previousUse) then p.applied=true end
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
                local lost=p.target and (not alive(p.target) or not E.IsSameTeam(p.target,hero.ref) and not seen(p.target))
                if p.phase and not p.phaseEnd then
                    p.phaseEnd=now
                    p.untilTime=math.min(p.untilTime,now+math.min(0.13,delayOut()+0.03))
                end
                if not lost and now<p.untilTime then return true end
                Combat.cancelCast(a,p)
            elseif a.failedItem==p.ref then a.failedItem=nil end
            if p.applied or spent or cooling then
                if m.glass() and m.glint() then a.lastCast,a.lastCastAt=p.ref,now end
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
    if a.execReady then a.execReady[ab]=false end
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
    local ok,result=pcall(Player.PrepareUnitOrders,hero.player_ref,kind,u,p,ab,issuer,a.ref,false,false,false,false,SCRIPT_ID)
    session.issuing=false
    if not ok then error(result) end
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
    local count=Combat.charges(ab)
    local previous=A.SecondsSinceLastUse and A.SecondsSinceLastUse(ab)
    local id=itemName(ab)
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
        if direct or not Combat.recover(a,ab,u,true) then Combat.retryItem(a,ab) end
        return false
    end
    if Data.mark_cast_in_flight then Data.mark_cast_in_flight(ab) end
    acknowledge(a,ab,caption)
    local p=a.pending
    if u and u==a.target then p.routeTarget,p.direct=u,direct end
    p.item,p.charges,p.target,p.effect,p.previousUse=id or true,count,u,effect,previous
    p.untilTime=now+windowTime
    if id=="item_manta" then
        p.untilTime=math.max(p.untilTime,now+0.1)
        if window and window.count>0 then p.applied=true end
    end
    return true
end
function Combat.castSpell(a,s,p,u,caption)
    local ab=s.ref
    if not validRef(ab) or u and not seen(u) then return false end
    local delay=Combat.castWindow(a,ab,s:point(),u and pos(u) or p)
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
local function safeStep(a,q)
    if not q then return false end
    if a==clone then return a.mode~="lane" and a.mode~="battle" and a.mode~="search" or Combat.pushPath(a.pos,q) end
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
local function bypass(a,p,stuck)
    local angle=(math.atan2 or math.atan)(p.y-a.pos.y,p.x-a.pos.x)
    local side=a.turn or 1
    local best,min=nil,math.huge
    for _,offset in ipairs({0.52,0.96,1.42,1.93,2.52}) do
        for _,sign in ipairs({side,-side}) do
            local r=angle+offset*sign
            local q=ground(a.pos+Vector(math.cos(r)*345,math.sin(r)*345,0))
            if clear(a.pos,q) and safeStep(a,q) then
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
    local stuck=now-tracker.since>=0.58
    local progress=a.progress
    if not progress or progress.label~=label or progress.goal:Distance2D(p)>245 or now-progress.last>0.8 then
        progress={label=label,goal=Vector(p.x,p.y,p.z),best=d,at=now}
        a.progress=progress
    elseif d<progress.best-55 then
        progress.best,progress.at=d,now
    elseif now-progress.at>1.1 and d>180 then
        stuck=true
        progress.at,progress.best=now,d
        a.route,a.refresh,a.localScan=nil,nil,nil
    end
    progress.last=now
    a.action=label
    if prev.kind=="move" and prev.label==label then
        local left=a.pos:Distance2D(prev.point)
        local similar=prev.goal:Distance2D(p)<115 or left>225 and
            toward(a.pos,prev.point,400):Distance2D(toward(a.pos,p,400))<96
        local ahead=(prev.point.x-a.pos.x)*(p.x-a.pos.x)+(prev.point.y-a.pos.y)*(p.y-a.pos.y)>0
        if not stuck and prev.detour and left>90 and now-prev.at<0.48 and safeStep(a,prev.point) and prev.goal:Distance2D(p)<400 then
            a.action="Обход"
            return true
        end
        local chase=label=="Погоня" or label=="Кайт"
        if chase and not stuck and ahead and left>24 and prev.point:Distance2D(p)<65 and safeStep(a,prev.point) and
            (N.IsRunning(a.ref) or now-prev.at<0.16) then return true end
        if not stuck and similar and ahead and left>75 and safeStep(a,prev.point)
            and (N.IsRunning(a.ref) or now-prev.at<0.16) then return true end
    end
    local q=toward(a.pos,p,math.min(880,d))
    if not clear(a.pos,q) then
        q=nil
        local path=GridNav and GridNav.BuildPath and GridNav.BuildPath(a.pos,p,false) or {}
        for _,v in ipairs(path) do
            local gap=a.pos:Distance2D(v)
            if gap>55 then
                local step=gap>880 and toward(a.pos,v,880) or v
                if clear(a.pos,step) and safeStep(a,step) then q=step elseif q then break end
                if gap>880 then break end
            end
        end
    end
    local detour=false
    if stuck or not safeStep(a,q) then
        if stuck then a.turn=-(a.turn or 1) tracker.since=now end
        q=bypass(a,p,stuck)
        if not q then
            a.pathFailure={label=label,pos=Combat.snapshot(a.pos),goal=Combat.snapshot(p),expires=now+0.14}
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
    if reflect(u) then return stop(a,"Blade Mail",true) end
    a.action,a.walk=label,nil
    local last=a.orders
    if last.kind=="attack" and last.target==u then
        local point=N.GetAttackAnimationTime and N.GetAttackAnimationTime(a.ref) or 0.3
        local current=N.GetAttackTarget and N.GetAttackTarget(a.ref)
        if now-last.at<0.08 or (not current or current==u) and
            (N.IsAttacking(a.ref) or now-last.at<math.max(0.22,point) or a.shot==u and now<a.nextAttack) then return true end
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
    if session.checking and session.safe[u]~=nil then return session.safe[u] end
    local valid=hostile(u) and (not Humanizer or not Humanizer.IsSafeTarget or Humanizer.IsSafeTarget(u))
    if session.checking then session.safe[u]=not not valid end
    return valid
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
    if session.barrierUnit~=u or session.barrierAt~=now then
        session.barrierUnit,session.barrierAt,session.barrierValue=u,now,Combat.readBarrier(u)
    end
    return session.barrierValue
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
    if not v then return end
    if not safeTarget(v.target) or reflect(v.target) or now>v.expires then a.volley=nil return end
    if has(a.ref,"modifier_item_hurricane_pike_range") then v.confirmed=true return v.target end
    if has(a.ref,"modifier_item_hurricane_pike_active") or not v.confirmed and now<v.pending then return v.target end
    if v.confirmed then a.disengage,a.reassess=v.target,now+0.65 end
    a.volley=nil
end
local function landing(a,p,ignore)
    if unsafe(a,p) or math.abs(a.pos.z-p.z)>120 then return false end
    for _,v in ipairs(a.enemies) do
        if v~=ignore and p:Distance2D(pos(v))<math.min(520,a.pos:Distance2D(pos(v))+65) then return false end
    end
    return true
end
local function pike(a,u,defensive)
    if a.protectAt==now or a==main and session.force or not defensive and m.predictMove() and Combat.inTransit(a,u) then return false end
    local mode=a.profile.pike()
    if mode==1 or not defensive and mode~=3 or not safeTarget(u) or not defensive and reflect(u) or protected(u) or volley(a) then return false end
    if has(u,"modifier_item_hurricane_pike_active") or (session.pushed==u and now<session.pushEnd) then return false end
    local d=a.pos:Distance2D(pos(u))
    if d>425+(N.GetCastRangeBonus and N.GetCastRangeBonus(a.ref) or 0) or d<1 or not defensive and (E.GetHealth(u)<=damage(a,u) or not Combat.canAttack(a.ref,u)) then return false end
    local item=ready(a,PIKE)
    if not item then return false end
    local away=toward(a.pos,pos(u),-425)
    if not landing(a,away,u) or not Combat.pushPath(a.pos,away) then return false end
    if a.target==u and hp(a.ref)>=46 and #session.fields>0
        and Combat.fieldScore(a.pos,pos(u),0.25)>Combat.fieldScore(away,pos(u),0.25) then return false end
    if not defensive and (a.boostUntil and now<a.boostUntil or a.landedFor==u and now<a.landUntil) then return false end
    if use(a,item,u,"Пика") then
        session.pushed,session.pushEnd=u,now+0.65
        a.volley={target=u,pending=now+0.52,expires=now+5.7}
        return true
    end
    return false
end
function Engine.duo.chasePike(a,u,d)
    if m.predictMove() and Combat.inTransit(a,u) then a.aimAt=nil return false end
    if a==main and session.force or a.profile.pike()~=3 or not a.profile.chase() or d<a.range+110 or d>a.range+900
        or not E.GetRotation or volley(a) or a.boostUntil and now<a.boostUntil or a.protectAt==now
        or a.dist<410 or a==clone and a.ttl>0 and a.ttl<0.8 then return false end
    local item=ready(a,PIKE)
    if not item then return false end
    local p=pos(u)
    local future=Combat.intercept(a,u,0.38)
    if a.aimAt and (a.aimAt~=u or now-a.aimSince>0.72) then a.aimAt=nil end
    if not future or future:Distance2D(p)>310 or a.pos:Distance2D(future)<d-25 then return false end
    local rotation=E.GetRotation(a.ref)
    local dir=rotation and rotation:GetForward()
    if not dir then return false end
    local length=special(item,"push_length")
    if length<300 or length>900 then length=600 end
    if d>a.range+length then return false end
    local aim=Combat.pikeAim(a,u,p,future,d,length,dir)
    if not aim then a.aimAt=nil return false end
    if aim.turn then
        if not a.aimAt then a.aimAt,a.aimSince=u,now end
        if now-a.aimSince>0.34 then return false end
        local face=toward(a.pos,aim.point,math.min(320,length*0.55))
        return move(a,face,"Поворот Pike")
    end
    a.aimAt=nil
    if use(a,item,a.ref,"Рывок") then
        a.landedFor,a.landUntil=u,now+1.05
        a.pending.origin=Vector(a.pos.x,a.pos.y,a.pos.z)
        a.pending.landing=aim.point
        a.pending.untilTime=now+0.32+2*delayOut()
        a.boostUntil=now+0.65
        return true
    end
    return false
end
function Combat.pushActive()
    return has(main.ref,"modifier_item_forcestaff_active") or has(main.ref,"modifier_item_hurricane_pike_active")
end
function Combat.pushHero(a,item,state)
    if session.force or Combat.pushActive() then return false end
    local length=special(item,"push_length")
    if length<300 or length>900 then length=600 end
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
    local finished=push.observed or spent and moved>=push.length*0.94 and now-push.at>=0.26
    if not finished and (now<push.deadline or spent and now<push.at+1.4) then return end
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
    local endPos=ground(ally.pos+dir:Scaled(600))
    if endPos:Distance2D(pos(ally.threat))<ally.dist+300 or not landing(ally,endPos) then return false end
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
        local rank=hp(u)*2+math.min(100,E.GetHealth(u)*0.1)-0.07*d+(N.IsRanged(u) and 0 or 60)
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
            if ab and a.pos:Distance2D(main.pos)<=A.GetCastRange(ab)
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
        if ab and (not supportBuff[id] or not has(ally.ref,supportBuff[id])) and a.pos:Distance2D(ally.pos)<=A.GetCastRange(ab) and use(a,ab,ally.ref,"Помощь") then return true end
    end
    return false
end
local function summon(target)
    if not m.spawn() or alive(clone.ref) then return false end
    local s=spell(main,D)
    if not s then return false end
    local limit=math.max(0,s:range()-16)
    local origin=main.pos
    local protect=danger(main) or main.dist<320
    local enemy=target or protect and main.threat
    local delay=math.min(0.65,(A.GetCastPoint(s.ref) or 0)+delayOut()+0.16)
    local aim=enemy and Combat.intercept(main,enemy,delay) or Combat.spawnLane()
    local gap=origin:Distance2D(aim)
    local dx,dy=(aim.x-origin.x)/math.max(1,gap),(aim.y-origin.y)/math.max(1,gap)
    if gap<1 then dx,dy=1,0 end
    local ideal=math.max(180,main.range*(protect and 0.86 or 0.75))
    local best,min=nil,math.huge
    local function consider(q)
        local travel=origin:Distance2D(q)
        if travel>limit+0.01 then return end
        local d=q:Distance2D(aim)
        local cost=d
        if enemy then
            local current=q:Distance2D(pos(enemy))
            cost=math.abs(d-ideal)+math.max(0,d-main.range+20)*2+math.max(0,current-main.range)*0.45
            cost=cost+math.max(0,225-travel)*1.5+math.max(0,300-current)*2
            if protect then cost=cost+math.abs(travel-395)*0.45 end
            if #session.fields>0 then cost=cost-Combat.fieldScore(q,aim,delay)*0.72 end
        end
        for _,u in ipairs(main.enemies) do
            if u~=enemy then cost=cost+math.max(0,780-q:Distance2D(pos(u)))*1.6 end
        end
        if cost>=min or math.abs(q.z-origin.z)>95 or unsafe(main,q) or not Combat.pushPath(origin,q) then return end
        if GridNav and GridNav.IsTraversable and not GridNav.IsTraversable(q) then return end
        if FogOfWar and FogOfWar.IsPointVisible and not FogOfWar.IsPointVisible(Vector(q.x,q.y,q.z+24)) then return end
        if clear(origin,q) then best,min=q,cost end
    end
    local function sample(along,side)
        local scale=math.min(1,limit/math.max(1,math.sqrt(along*along+side*side)))
        consider(ground(Vector(origin.x+(dx*along-dy*side)*scale,origin.y+(dy*along+dx*side)*scale,origin.z)))
    end
    if enemy then
        sample(gap-ideal,0)
        for _,side in ipairs({-1,1}) do sample(gap-ideal*0.8,side*ideal*0.6) end
        for _,zone in ipairs(session.fields) do
            if zone.ends>now+delay+0.4 then consider(zone.pos) end
        end
    else sample(gap,0) end
    for i=0,11 do
        local angle=i*math.pi/6
        local x,y=math.cos(angle),math.sin(angle)
        sample(x*limit,y*limit)
        sample(x*limit*0.52,y*limit*0.52)
    end
    if not best then consider(origin) end
    if best and castAt(main,s,best,"Призыв") then
        session.summonedAt=now
        return true
    end
    return false
end
local controlItems={item_sheepstick=true,item_abyssal_blade=true,item_rod_of_atos=true,item_gungir=true}
local controlMods={"modifier_sheepstick_debuff","modifier_lion_voodoo","modifier_rod_of_atos_debuff","modifier_gungnir_debuff","modifier_bashed"}
local controlStates={}
for _,name in ipairs({"STUNNED","HEXED","ROOTED","NIGHTMARED"}) do
    local key=Enum.ModifierState and Enum.ModifierState["MODIFIER_STATE_"..name]
    if key then controlStates[key]=true end
end
function Combat.heldTime(u)
    if session.heldRef==u and session.heldAt==now then return session.heldTime end
    local left=0
    if N.GetStatesDuration and next(controlStates) then
        local ok,durations=pcall(N.GetStatesDuration,u,controlStates,true)
        if ok and type(durations)=="table" then
            for _,v in pairs(durations) do if type(v)=="number" and v>left and v<60 then left=v end end
        end
    end
    if N.GetModifier and Modifier and Modifier.GetDieTime then
        local clock=Combat.clock(now)
        for _,id in ipairs(controlMods) do
            local mod=N.GetModifier(u,id)
            local ending=mod and Modifier.GetDieTime(mod)
            if type(ending)=="number" and ending>clock and ending-clock<60 then left=math.max(left,ending-clock) end
        end
    end
    session.heldRef,session.heldAt,session.heldTime=u,now,left
    return left
end
function Combat.impactTime(a,u,id,ab)
    local cast=ab and A.GetCastPoint(ab) or 0
    local turn=Combat.faceTime(a,pos(u))
    local delay=math.min(0.35,delayOut()+turn)+cast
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
    local r=A.GetCastRange(ab) or 0
    return r>0 and r+(N.GetCastRangeBonus and N.GetCastRangeBonus(a.ref) or 0) or 0
end
Combat.defenseItems={item_manta="purge",item_satanic="purge",item_black_king_bar="immune",item_lotus_orb="reflect"}
function Combat.defense(u)
    if not m.adaptive() then
        local barrier=Combat.barrier(u)
        if barrier then return {barrier=barrier} end
        return
    end
    local s=session.defenses[u]
    if s and s.at==now then return s end
    if not seen(u) then return end
    if not s then s={} session.defenses[u]=s end
    if s.at and now-s.at>1.5 then s.probeUntil,s.retryAt,s.cleanUntil,s.items,s.scan=nil,nil,nil,nil,nil end
    local consumed=false
    s.at,s.barrier=now,Combat.barrier(u)
    s.purge,s.immune,s.reflect=false,false,false
    if not s.scan or now>=s.scan then
        local prev=s.items or {}
        s.scan,s.items=now+0.15,{}
        for i=0,5 do
            local item=slotItem(u,i)
            local kind=item and Combat.defenseItems[itemName(item)]
            if kind then s.items[item]=prev[item] or {kind=kind} end
        end
    end
    for ab,info in pairs(s.items) do
        if validRef(ab) then
            local available=(A.GetCooldown(ab) or 0)<=0
            if info.kind=="purge" and info.ready and not available then consumed=true end
            if available then s[info.kind]=true end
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
function Combat.markEvent(u,active)
    if active then session.marks[u]={active=true}
    else session.marks[u]={follow=true,expires=now+1.5} end
end
Combat.blinks={item_blink=1200,item_overwhelming_blink=1200,item_swift_blink=1200,item_arcane_blink=1400}
function Combat.remaining(u,id)
    local mod=N.GetModifier and Modifier and Modifier.GetDieTime and N.GetModifier(u,id)
    local ending=mod and Modifier.GetDieTime(mod)
    if type(ending)~="number" or not (ending>0 and ending<math.huge) then return math.huge end
    return ending-(Combat.clock(now))
end
function Combat.thorn(a,u,followOnly,ending)
    local mark=session.marks[u]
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
function Combat.list(a)
    if not a.list or a.listTick~=session.frameTick then
        a.listTick,a.list=session.frameTick,a.profile.items.get_all_items_array() or {}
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
function Combat.setItems(a,target)
    a.defense=Combat.defense(target)
    a.fast={}
    local mode=a.profile.manta()
    if mode==1 or mode==2 then a.fast.item_manta=Combat.mantaReady(a) end
    a.thornEnabled=false
    local ui=a.profile.items
    local quick=m.quick()
    local list,map,breaks={},{},{}
    local silence=target and (has(target,SILENCE) or has(target,"modifier_orchid_malevolence_debuff"))
    local hex=target and (has(target,"modifier_sheepstick_debuff") or has(target,"modifier_lion_voodoo")
        or (session.hard[target] or -math.huge)>now)
    local mark=session.marks[target]
    if mark and mark.active and not has(target,SILENCE) then Combat.markEvent(target,false) mark=session.marks[target] end
    local chained=mark and mark.pending and now<mark.expires
    local pending=session.holds[target]
    local chain=m.chain()
    local left
    local ethereal=m.ethereal()
    local flying=Combat.etherealFlying(target)
    local active=ethereal and has(target,"modifier_item_ethereal_blade_ethereal")
    local shield=N.IsLinkensProtected and N.IsLinkensProtected(target)
    local channel=N.IsChannellingAbility(target)
    local holdHex=chained or silence
    if not m.burst() and chain and silence and not chained and not hex then
        local id=has(target,SILENCE) and SILENCE or "modifier_orchid_malevolence_debuff"
        holdHex=Combat.remaining(target,id)>Combat.impactTime(a,target,"item_sheepstick",findItem(a,"item_sheepstick"))+0.03
    end
    if m.burst() then holdHex=false end
    local checked={}
    local function blocked(id)
        if a.defense and a.defense.barrier and id~="item_black_king_bar" and id~="item_manta" and id~="item_satanic" then return true end
        if Combat.blinks[id] or id==PIKE or id==THORN or id=="item_manta" and mode~=3 then return true end
        if id==ETHEREAL and (active or flying) or flying and Combat.magicItem(id) then return true end
        if id=="item_orchid" then return a.defense and a.defense.probeUntil and now<a.defense.probeUntil or hex or silence or mark and (not mark.expires or now<mark.expires) end
        if not controlItems[id] then return false end
        if (id=="item_sheepstick" or id=="item_abyssal_blade") and (holdHex or (session.hard[target] or -math.huge)>now) then return true end
        if not chain then return id=="item_sheepstick" and hex end
        if channel and (id=="item_sheepstick" or id=="item_abyssal_blade") then
            return hex or chained or silence
        end
        if pending and now<pending then return true end
        if left==nil then left=Combat.heldTime(target) end
        if left<=0 then return hex end
        if checked[id]==nil then checked[id]=left>Combat.impactTime(a,target,id,findItem(a,id))+0.04 end
        return checked[id]
    end
    for _,id in ipairs(Combat.list(a)) do
        if id==THORN then a.thornEnabled=true
        elseif not blocked(id) then
            if (quick or m.burst() and id=="item_sheepstick") and directItems[id] and not shield and findItem(a,id) then
                a.fast[id]=ready(a,id)
            elseif id=="item_black_king_bar" and quick then
                if a.closeEnemies>=a.profile.bkb() and not has(a.ref,"modifier_black_king_bar_immune") then
                    if danger(a) or a.hit then a.fast[id]=true
                    else list[#list+1],map[id]=id,true end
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
    a.fluxBreak=false
    for _,id in ipairs(ui.linkbreaker_items()) do
        if id==Q then a.fluxBreak=true end
        if not blocked(id) then breaks[#breaks+1]=id end
    end
    items.items_list,items.items_list_by_name,breaker.items_list=list,map,breaks
end
function Combat.waitInvis(a)
    if a.invisAt~=now then
        a.invisAt,a.waitInvisible=now,false
        for _,id in ipairs(a.profile.items.wait_invis_mods()) do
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
    local mode=a.profile.manta()
    if mode~=1 and mode~=2 or a==clone and Combat.helping(a) then return false end
    if not active and (a.mode=="manual" or a.mode=="cursor") then return false end
    if active and not a.fast.item_manta then return false end
    if not Combat.needsCleanse(a.ref) then return false end
    local ab
    if active then ab,a.fast.item_manta=a.fast.item_manta,nil else ab=Combat.mantaReady(a) end
    return ab and use(a,ab,nil,"Очищение") or false
end
function Combat.immunity(a)
    if a.fast.item_black_king_bar and not Combat.waitInvis(a) then
        local ab=ready(a,"item_black_king_bar")
        if ab and use(a,ab,nil,"BKB") then return true end
    end
    return false
end
function Combat.reserveHold(a,u,id,ab)
    local expires=now+math.max(0.38,Combat.impactTime(a,u,id,ab)+0.16)
    if a.pending and a.pending.ref==ab then expires=math.max(expires,a.pending.untilTime+0.065) end
    session.holds[u]=expires
    if id=="item_sheepstick" or id=="item_abyssal_blade" then
        session.hard[u]=expires
    end
    if a.pending and a.pending.ref==ab then a.pending.hold=expires end
end
function Combat.followHex(a,u)
    if not m.burst() or has(u,SILENCE) or session.marks[u] and session.marks[u].pending then return end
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
    if best then best.follow={u=u,untilTime=now+math.max(0.55,min+0.35)} end
end
function Combat.quickTarget(a,u,id,d)
    local ab=a.fast[id]
    if not ab or d>Combat.itemReach(a,ab) or protected(u) then return false end
    a.fast[id]=nil
    if not use(a,ab,u,directItems[id]) then return false end
    if id=="item_sheepstick" then Combat.followHex(a,u) end
    if controlItems[id] then Combat.reserveHold(a,u,id,ab)
    elseif id=="item_orchid" then
        Combat.reserveSilence(a,u)
    end
    return true
end
function Combat.canOpen(a,d)
    focus.distance=d
    if a.validCombo==nil then
        local valid
        if type(rules.check_combo_target)=="function" then valid=rules.check_combo_target() end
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
        if d<=a.range and E.GetHealth(u)<=damage(a,u) and Combat.canAttack(a.ref,u) then return false end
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
    if not manta or a.profile.manta()~=1 or a.ttl>0 and a.ttl<0.7 then return false end
    if m.adaptive() and not danger(a) and Combat.inTransit(a,u) then return false end
    if d>a.range+50 and N.IsRunning(u) then
        local future=Combat.predict(a,u,0.22,0)
        if not future or a.pos:Distance2D(future)>d+20 then return false end
    end
    a.fast.item_manta=nil
    return use(a,manta,nil,"Manta")
end
local FIELD_THINKER="modifier_arc_warden_magnetic_field_thinker_evasion"
local function inField(u)
    return has(u,"modifier_arc_warden_magnetic_field_attack_speed")
        or has(u,"modifier_arc_warden_magnetic_field_attack_range")
        or has(u,"modifier_arc_warden_magnetic_field_evasion")
end
local function fieldSize(ab)
    local radius=special(ab,"radius")
    local duration=special(ab,"duration")
    if duration<=0 then duration=3+math.max(1,A.GetLevel and A.GetLevel(ab) or 1) end
    return radius>0 and radius or 300,duration
end
local function fieldCreated(u,mod)
    local caster=Modifier.GetCaster and Modifier.GetCaster(mod)
    if not caster or caster~=hero.ref and caster~=clone.ref then return end
    local center=pos(u)
    if not center then return end
    local t=Data.curtime
    local zone
    for i=#session.fields,1,-1 do
        local v=session.fields[i]
        if v.thinker==u or (v.caster==caster and not v.thinker and t-v.sent<1.6 and v.pos:Distance2D(center)<110) then
            zone=v
            break
        end
    end
    if not zone then
        local ab=Modifier.GetAbility and Modifier.GetAbility(mod)
        local owner=caster==hero.ref and hero or copy
        if not validRef(ab) and owner.ability_by_name then ab=owner.ability_by_name[W] end
        if not validRef(ab) then return end
        local r,duration=fieldSize(ab)
        zone={caster=caster,sent=t,r=r,duration=duration}
        session.fields[#session.fields+1]=zone
    end
    zone.pos,zone.thinker,zone.pending,zone.mod=Combat.snapshot(center),u,false,mod
    zone.points,zone.orbit=nil,nil
    zone.ab=zone.ab or Modifier.GetAbility and Modifier.GetAbility(mod)
    if not validRef(zone.ab) then
        local owner=caster==hero.ref and hero or copy
        zone.ab=owner.ability_by_name and owner.ability_by_name[W]
    end
    local owner=caster==main.ref and main or clone
    if owner.pending and owner.pending.field==zone then owner.pending.applied=true end
    zone.pull=Combat.pullRadius(zone.ab)
    zone.start,zone.ends=Combat.zoneTimes(mod,t,zone.duration,zone.duration+2)
end
local function updateFields()
    for i=#session.fields,1,-1 do
        local z=session.fields[i]
        local drop=now>=z.ends or z.thinker and not validRef(z.thinker)
        if z.pending then
            local ab=z.ab
            local valid=validRef(ab)
            if valid and A.IsInAbilityPhase(ab) then
                z.deadline=now+0.25
            elseif valid and (A.GetCooldown(ab) or 0)>0 or
                now>=z.start and not z.hadBuff and alive(z.caster) and inField(z.caster) then
                z.pending=false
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
    local ab=a.unit.ability_by_name[W]
    if not validRef(ab) then return end
    local turn=Combat.faceTime(a,p)
    local delay=delayOut()+(A.GetCastPoint(ab) or 0)+math.min(0.32,turn)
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
    return {aim=future,walk=walk,rate=rate,projected=projected}
end
function Engine.duo.route(a)
    if a.routeTick~=session.frameTick or a.routeTarget~=a.target then
        a.routeTarget,a.routeTick=a.target,session.frameTick
        a.castRoute=Engine.duo.fieldRoute(a)
    end
    return a.castRoute
end
function Engine.duo.forwardField(a,other,route,r,reach,shared)
    local origin,aim=a.pos,route.aim
    local length=math.min(reach,r*0.79,math.max(r*0.44,route.walk+speed(a.ref)*0.63))
    if N.IsRanged(a.target) then
        length=math.min(length,math.max(0,math.min(origin:Distance2D(pos(a.target)),route.projected)-r-18))
    end
    local function fit(q)
        if q:Distance2D(origin)>math.min(reach,r*0.92) or not clear(origin,q)
            or GridNav and GridNav.IsTraversable and not GridNav.IsTraversable(q) then return false end
        return Combat.pushPath(origin,q)
    end
    local point=toward(origin,aim,length)
    if shared and other.target==a.target and point:Distance2D(other.pos)>r*0.9 then
        local gap=origin:Distance2D(other.pos)
        local mid=toward(origin,other.pos,gap*0.5)
        local q=toward(mid,aim,math.max(0,math.min(length,r*0.90-gap*0.5)))
        if fit(q) and q:Distance2D(other.pos)<r*0.95 and q:Distance2D(aim)<origin:Distance2D(aim) then return q end
    end
    if fit(point) then return point end
    point=toward(origin,aim,length*0.5)
    if fit(point) then return point end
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
    if not clear(center,mid) or not Combat.pushPath(center,mid) then return end
    local function try(side)
        local shift=Vector(-dy*side,dx*side,0)
        local p=ground(mid+shift)
        if p:Distance2D(a.pos)>reach or p:Distance2D(center)>r-8 then return end
        local q=first and first.pos or ground(mid-shift)
        if first then
            if p:Distance2D(q)<radius*1.18 or q:Distance2D(center)>otherR-4 or q:Distance2D(mid)>otherR-12 then return end
        elseif b.pos:Distance2D(q)>otherReach or center:Distance2D(q)>otherR-8 then return end
        return p,q
    end
    local p,q=try(radius*0.77)
    if not p then p,q=try(-radius*0.77) end
    if not p then p,q=try(radius*0.65) end
    if not p then p,q=try(-radius*0.65) end
    return p,q
end
local function partnerField(a,b,protect)
    if not a.target or b.target~=a.target or not b.profile.spells(W) or
        not b.pos or not alive(b.ref) or N.IsChannellingAbility(b.ref) or
        not protect and b.pos:Distance2D(pos(a.target))>b.range then return end
    local ab=b.unit.ability_by_name[W]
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
        or second:Distance2D(b.pos)>math.min(math.max(0,other:range()-8),radius*0.9) then return end
    return first,second
end
local function sendField(a,s,p,r,duration,point,other,second,join,protect)
    local zone={caster=a.ref,ab=s.ref,pos=Combat.snapshot(p),r=r,pull=Combat.pullRadius(s.ref),duration=duration,sent=now,start=now+point,
        pending=true,hadBuff=inField(a.ref),deadline=now+point+0.28,ends=now+point+duration,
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
        join.second,join.paired=nil,true
        if protect then join.anchor,zone.mate=zone.anchor,join end
    end
    return true
end
local function edgeOffset(r)
    return r-math.min(4,900/r)
end
local function coverPoints(a,b,r,reach,ab)
    local center=main.pos
    local otherR=fieldSize(ab)
    local partner=Data.init_ability(ab)
    if not partner then return end
    local otherReach=math.max(0,partner:range()-8)
    local first,second=edgeOffset(r),edgeOffset(otherR)
    if N.IsRunning(main.ref) then
        local lead=math.min(0.19,delayOut()+(A.GetCastPoint(ab) or 0)*0.5)
        local travel=math.min(85,speed(main.ref)*lead)
        local inset=math.max(22,travel*travel/math.max(1,math.min(r,otherR))+8)
        first,second=math.max(r*0.82,r-inset),math.max(otherR*0.82,otherR-inset)
    end
    local threat=main.threat or main.target
    local function try(axis,sign)
        if axis:Distance2D(center)<1 then return end
        local p=toward(center,axis,-first*sign)
        local q=toward(center,axis,second*sign)
        if a.pos:Distance2D(p)<=reach and b.pos:Distance2D(q)<=otherReach then return p,q end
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
        or N.IsChannellingAbility(a.ref) or N.IsAttacking(a.ref) and a.orders.kind=="attack" and not a.orders.released then return false end
    for _,zone in ipairs(session.fields) do
        local anchor=zone.anchor
        if anchor and zone.target==a.target and zone.ends>now+0.45 and not zone.pending and (zone.second or zone.mate) then
            local gap=a.pos:Distance2D(anchor)
            local mate=zone.mate
            local outside=a.pos:Distance2D(zone.pos)>=zone.r or mate and a.pos:Distance2D(mate.pos)>=mate.r
            if outside and gap>=40 and gap<=90 and (not mate or mate.ends>now+0.45 and mate.liveAt==now)
                and anchor:Distance2D(pos(a.target))<=a.range-10 and not unsafe(a,anchor) and clear(a.pos,anchor)
                and (not a.returnAt or now-a.returnAt>0.6) then
                a.returnAt=now
                return move(a,anchor,"Под купол")
            end
        end
    end
    return false
end
function Combat.adjustCover(a,first,desired,enemy,r,reach)
    local center=main.pos
    local offset=center:Distance2D(desired)
    local gap=center:Distance2D(a.pos)
    if offset<1 or gap<1 or gap>reach+offset then return end
    local cosine=(gap*gap+offset*offset-reach*reach)/(2*gap*offset)
    local angle=math.acos(math.max(-1,math.min(1,cosine)))
    local axis=(math.atan2 or math.atan)(a.pos.y-center.y,a.pos.x-center.x)
    local best,min=nil,math.huge
    for _,sign in ipairs({1,-1}) do
        local theta=axis+sign*angle
        local q=ground(center+Vector(math.cos(theta)*offset,math.sin(theta)*offset,0))
        local deviation=q:Distance2D(desired)
        if deviation<min and deviation<r*0.58 and q:Distance2D(first.pos)>(first.r+r)*0.84
            and (enemy:Distance2D(first.pos)>first.r or q:Distance2D(enemy)>r)
            and a.pos:Distance2D(q)<=reach+1 then best,min=q,deviation end
    end
    return best
end
local function coverOriginal(a)
    if m.fieldMode()~=3 or not clone.joined or main.mode~="battle" or clone.mode~="battle"
        or not main.target or main.target~=clone.target or not alive(main.ref) or not alive(clone.ref)
        or not safeTarget(main.target) or reflect(main.target) then return false end
    local other=a==main and clone or main
    if not a.profile.spells(W) or not other.profile.spells(W) then return false end
    local route=Engine.duo.route(main)
    if route==false then
        for _,z in ipairs(session.fields) do
            if z.protect and z.target==a.target then z.second,z.anchor=nil,nil end
        end
        if a==main or a.pos:Distance2D(main.pos)<260 then a.fieldAttempt=now end
        return false
    end
    if not route and Combat.recenter(a) then return true end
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
                end
            elseif z.second then
                if d<=z.r+90 and now-z.sent<0.7 then a.fieldAttempt=now else z.second=nil end
            end
        elseif d<z.r and z.ends>now then
            if z.caster==other.ref and not z.pending and d>z.r*0.55 and not z.paired and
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
    local reach=math.max(0,s:range()-8)
    local point=math.max(0,s:point())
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
            first.second=nil
            return false
        end
        if first.moving then first.second=nil return false end
        if d<1 then
            local q=toward(main.pos,pos(main.target),-edgeOffset(r))
            if a.pos:Distance2D(q)>reach then return false end
            return sendField(a,s,q,r,duration,point,other,nil,first,true)
        end
        local offset=N.IsRunning(main.ref) and math.max(r*0.82,r-22) or edgeOffset(r)
        local p=toward(main.pos,first.pos,-offset)
        local enemy=pos(main.threat or main.target)
        if enemy:Distance2D(first.pos)<=first.r and enemy:Distance2D(p)<=r then
            local q=toward(main.pos,enemy,-edgeOffset(r))
            if q:Distance2D(enemy)>r and q:Distance2D(a.pos)<=reach then p=q end
        end
        if a.pos:Distance2D(p)>reach then
            local alternative=Combat.adjustCover(a,first,p,enemy,r,reach)
            if alternative then return sendField(a,s,alternative,r,duration,point,other,nil,first,true) end
            local walk=(a.pos:Distance2D(p)-reach+60)/speed(a.ref)
            if a==clone and walk<1.4 and first.ends-now>walk+point+delayOut()+0.3
                and (a.ttl<=0 or a.ttl>walk+point+delayOut()) then
                return move(a,toward(p,a.pos,math.max(0,reach-60)),"К куполу")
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
        if mate then p,q=Engine.duo.forwardPair(a,other,route,r,reach,fieldSize(ab),math.max(0,mate:range()-8)) end
        if not p then return false end
    else p,q=coverPoints(a,other,r,reach,ab) end
    if not p then
        local gap=main.pos:Distance2D(clone.pos)
        local cloneSpell=a==clone and s or Data.init_ability(ab)
        local maxGap=cloneSpell and cloneSpell:range()+fieldSize(cloneSpell.ref)-55 or 0
        if gap>maxGap and gap<=maxGap+330 and not danger(main) then
            a.fieldAttempt=now
            if a==clone then return move(a,toward(main.pos,a.pos,math.max(100,maxGap-60)),"К куполу") end
        elseif a==clone then a.fieldAttempt=now end
        return false
    end
    a.fieldAttempt=now
    if not sendField(a,s,p,r,duration,point,other,q,nil,true) then return false end
    a.protectAt=now
    return true
end
local function field(a)
    if a.fieldAttempt==now then return false end
    a.fieldAttempt=now
    local s=spell(a,W)
    if not s then return false end
    local r,duration=fieldSize(s.ref)
    local point=math.max(0,s:point())
    local reach=math.max(0,s:range()-8)
    local other=a==clone and main or clone
    local mode=m.fieldMode()
    local route=Engine.duo.route(a)
    if route==false then return false end
    local covered,renew,join,nearest=false,false,nil,nil
    local leaving=false
    local nextPos=route and toward(a.pos,route.aim,math.min(r*0.52,speed(a.ref)*(point+delayOut()+0.28)))
    local gap=alive(other.ref) and other.pos and a.pos:Distance2D(other.pos) or math.huge
    for _,z in ipairs(session.fields) do
        local d=z.pos:Distance2D(a.pos)
        if z.pending and d<z.r+2*r then return false end
        if z.ends<=now+point+0.04 then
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
            if a.target and N.IsRanged(a.target) then
                local enemy=pos(a.target)
                local away=math.min(r*0.6,r+40-p:Distance2D(enemy),reach)
                if away>0 then
                    local q=toward(p,enemy,-away)
                    if q:Distance2D(a.pos)<=math.min(reach,r*0.9) and
                        (not shared or q:Distance2D(other.pos)<=r*0.9) then p=q end
                end
            end
        end
    end
    for _,z in ipairs(session.fields) do
        if z.ends>now+point+0.04 and z.pos:Distance2D(p)<math.min(z.r,r)*0.95 then return false end
    end
    return sendField(a,s,p,r,duration,point,other,second,join)
end
local function armTime(ab)
    local t=special(ab,"base_activation_delay")
    if t<=0 then t=special(ab,"activation_delay") end
    return t>0 and t<=5 and t or 1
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
        return {u=u,at=now,x=p.x,y=p.y}
    end
    local dt=now-sample.at
    if dt<0.055 then return sample end
    local vx,vy=(p.x-sample.x)/dt,(p.y-sample.y)/dt
    local rate=math.sqrt(vx*vx+vy*vy)
    local limit=speed(u)
    sample.x,sample.y,sample.at=p.x,p.y,now
    if rate<35 or rate>limit*1.35 then sample.vx,sample.vy=nil,nil return sample end
    local k=math.min(1,limit/rate)
    if sample.vx and vx*sample.vx+vy*sample.vy<rate*math.sqrt(sample.vx^2+sample.vy^2)*0.55 then
        sample.turnUntil=now+0.14
    end
    sample.vx,sample.vy=vx*k,vy*k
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
    if a.watch and a.watch.u==u and a.watch.unstable and now<a.watch.unstable then return pos(u) end
    local sample=a.motion
    if sample and sample.u==u and sample.vx and now-sample.at<0.14 then
        local p=pos(u)
        return Vector(p.x+sample.vx*t,p.y+sample.vy*t,p.z)
    end
    return rules.predict_pos and rules.predict_pos(a.ref,u,t,cast) or pos(u)
end
function Combat.intercept(a,u,base)
    local p=pos(u)
    if not m.predictMove() or not N.IsRunning(u) or N.IsChannellingAbility(u) then return p end
    local turn=Combat.faceTime(a,p)
    local horizon=math.min(0.7,base+delayOut()+math.min(0.2,turn))-Combat.heldTime(u)
    if horizon<=0 then return p end
    if a.motion and a.motion.turnUntil and now<a.motion.turnUntil then horizon=horizon*0.3 end
    local q=Combat.predict(a,u,horizon,0)
    if not q then return p end
    local length=math.min(300,speed(u)*horizon,q:Distance2D(p))
    return walkableLead(p,q,length)
end
function Engine.duo.spark(a,u,timed)
    local s=spell(a,F)
    if not s then return false end
    if N.IsMagicImmune and N.IsMagicImmune(u) and not timed then return false end
    if not timed and m.sparkLead()>0 and Combat.inTransit(a,u) then return false end
    local p=pos(u)
    local turn=Combat.faceTime(a,p)
    local delay=s:point()+armTime(s.ref)+math.min(0.4,turn+delayOut())
    local radius=s:special_value("radius") or 0
    if radius<=0 then radius=375 end
    if N.IsRunning(u) and not N.IsChannellingAbility(u) then
        local ahead=math.min(3.5,math.max(0,delay-Combat.heldTime(u)))*m.sparkLead()/100
        local predicted=ahead>0 and Combat.predict(a,u,ahead,s:cast_time_timer())
        if predicted then
            local lead=math.min(predicted:Distance2D(p),speed(u)*ahead)
            p=walkableLead(p,predicted,lead)
        end
    end
    local trap=Engine.duo.trap(a,u,p,radius)
    local reach=math.max(0,s:range()-8)
    if a.pos:Distance2D(trap)<=reach then p=trap end
    local d=a.pos:Distance2D(p)
    if d>reach+radius*0.45 then return false end
    if d>reach then
        local edge=toward(a.pos,p,reach)
        if not clear(p,edge) then return false end
        p=edge
    end
    if castAt(a,s,p,"Искра") then
        session.trap={u=u,source=a.ref,p=p,untilTime=now+delay}
        a.pending.trap=session.trap
        return true
    end
    return false
end
function Engine.duo.flux(a,u)
    if a.defense and a.defense.probeUntil and now<a.defense.probeUntil then return false end
    if protected(u) or has(u,"modifier_slark_dark_pact_pulses") then return false end
    local valid
    if type(rules.target_check)=="function" then valid=rules.target_check(Q) end
    if valid==false or valid==nil and not Combat.availableEnemy(u) then return false end
    local s=spell(a,Q)
    if s and a.pos:Distance2D(pos(u))<=s:range() then return Combat.castSpell(a,s,nil,u,"Поток") end
    return false
end
function Engine.duo.approach(a,u)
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
        if alternative:Distance2D(p)<=a.range and safeStep(a,alternative) and clear(a.pos,alternative)
            and not unsafe(a,alternative) then goal=alternative end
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
function Engine.duo.strike(a,u)
    local d=a.pos:Distance2D(pos(u))
    if Engine.duo.windingUp(a,u,d) then a.action="Атака" return true end
    if d>a.range then
        if a.disengage==u and now<a.reassess then return stop(a,"После Pike") end
        local moved=Engine.duo.approach(a,u)
        if a==clone and a.shot==u and now<a.nextAttack and a.orders.kind=="move" then
            a.stepShot=a.nextAttack
        end
        return moved
    end
    a.disengage=nil
    if not Combat.canAttack(a.ref,u) then
        if d>a.range*0.94 then return Engine.duo.approach(a,u) end
        return stop(a,"Нет атаки")
    end
    if a==clone and m.kite() and a.shot==u and now<a.nextAttack then
        if a.stepShot==a.nextAttack and a.orders.kind=="move" then
            local q=a.orders.point
            local p=pos(u)
            local towardEnemy=(q.x-a.pos.x)*(p.x-a.pos.x)+(q.y-a.pos.y)*(p.y-a.pos.y)
            if a.orders.label=="Кайт" or towardEnemy>0 and d>0.63*a.range then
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
            if landing(a,q,u) and clear(a.pos,q) and move(a,q,label) then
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
function Combat.breakLink(a,u)
    if not m.link() or not N.IsLinkensProtected or not N.IsLinkensProtected(u) then
        session.links[u]=nil
        return false
    end
    if (session.links[u] or -math.huge)>now or not a.fluxBreak or not a.profile.spells(Q)
        or Combat.waitInvis(a) or volley(a) or has(u,"modifier_antimage_counterspell")
        or has(u,"modifier_item_lotus_orb_active") or has(u,"modifier_invulnerable")
        or N.IsMagicImmune and N.IsMagicImmune(u) then return false end
    local s=spell(a,Q)
    if not s then return false end
    local d=a.pos:Distance2D(pos(u))
    if d>s:range() or d<=a.range and E.GetHealth(u)<=damage(a,u) and Combat.canAttack(a.ref,u) then return false end
    local projectile=special(s.ref,"projectile_speed")
    local flight=projectile>100 and d/projectile or 0
    local turn=Combat.faceTime(a,pos(u))
    if not Combat.castSpell(a,s,nil,u,"Сбить Linken’s") then return false end
    local deadline=now+math.min(0.35,turn)+s:point()+2*delayOut()+0.09
    a.pending.untilTime=math.max(a.pending.untilTime,deadline)
    a.pending.target,a.pending.link=u,deadline+flight+0.08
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
    if a~=clone or not a.reach or a.reach>=2000 or a.ttl<0.82 or not a.profile.blink()
        or not FogOfWar or not FogOfWar.IsPointVisible or a.teleport or Combat.helping(a)
        or a.boostUntil and now<a.boostUntil then return a.reach end
    if a.reachAt==now then return a.fightRange end
    local ab,_,limit=Combat.blinkItem(a)
    a.reachAt=now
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
    return not unsafe(a,q) and #(Towers.InRadius(q,920,hero.team,FOE) or {})==0
end
function Combat.castBlink(a,q,ab,id,u)
    local cast
    if A.CastPosition and not (a.failedItem==ab and now-a.failedAt<1 and a.failCount%2==1) then
        local ok,result=pcall(A.CastPosition,ab,q,false,false,false,SCRIPT_ID,false)
        cast=ok and result~=false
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
    local function consider(goal,turn)
        if turn and (not m.predictMove() or a.pos:Distance2D(goal)<1) then return end
        local q=turn and toward(a.pos,goal,length) or goal
        local gap=q:Distance2D(future)
        if q:Distance2D(p)<205 or gap>a.range-12 or gap<215 or gap>d-240 then return end
        local score=gap+(turn and 55 or 0)-Combat.fieldScore(q,future,0.4)
        if score>=min or not Combat.pushPath(a.pos,q) or not clear(a.pos,q) or not landing(a,q,u)
            or GridNav and GridNav.IsTraversable and not GridNav.IsTraversable(q) then return end
        for _,v in ipairs(a.enemies) do if v~=u and q:Distance2D(pos(v))<650 then return end end
        if FogOfWar and FogOfWar.IsPointVisible and not FogOfWar.IsPointVisible(Vector(q.x,q.y,q.z+24)) then return end
        if #(Towers.InRadius(q,900,hero.team,FOE) or {})>0 then return end
        best,min={point=q,turn=turn},score
    end
    local path=a.pos:Distance2D(future)
    if path<1 then return end
    local alignment=(dir.x*(future.x-a.pos.x)+dir.y*(future.y-a.pos.y))/path
    if alignment>=0.97 or alignment>0.78 and #session.fields>0 then
        consider(ground(a.pos+dir:Scaled(length)),false)
    end
    consider(future,true)
    for _,z in ipairs(session.fields) do
        if z.ends>now+0.8 and math.abs(a.pos:Distance2D(z.pos)-length)<z.r then consider(z.pos,true) end
    end
    return best
end
function Combat.jump(a,p,u)
    if not FogOfWar or not FogOfWar.IsPointVisible or not (A.CastPosition or O.DOTA_UNIT_ORDER_CAST_POSITION)
        or a.teleport or volley(a) or Combat.helping(a) or a==main and session.force
        or a.ttl>0 and a.ttl<0.7 then return false end
    local d=a.pos:Distance2D(p)
    local close=u and d<=a.range+65
    if u then
        if not a.profile.blink() or d<425 or d>a.range+2200 or not safeTarget(u)
            or a.boostUntil and now<a.boostUntil or close and (#session.fields==0 or inField(a.ref)
            or Combat.fieldScore(a.pos,p,0.2)>0 or E.GetHealth(u)<=damage(a,u)) then return false end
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
    local paired=u and m.fieldMode()==3 and clone.joined and alive(partner.ref) and partner.target==u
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
    local mark=session.marks[u]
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
    if d<=a.range and E.GetHealth(u)<=damage(a,u) then return false end
    local q=a.unit.ability_by_name[Q]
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
    if a~=clone or not a.partner or a.partner~=main or not clone.joined or not m.fastField() or not m.aidField()
        or not a.profile.spells(W) or not main.profile.spells(W) or not m.fieldLead() or not alive(main.ref)
        or a.fieldAttempt==now or main.teleport or Combat.helping(main) or Combat.waitInvis(main)
        or not main.target or main.target~=a.target or protected(a.target) or not Combat.availableEnemy(a.target)
        or inField(main.ref) or N.IsChannellingAbility(main.ref) or main.aimAt or main.pending and main.pending.landing then return false end
    local u=a.target
    local p=pos(u)
    local gap=main.pos:Distance2D(p)
    if a.pos:Distance2D(p)<=a.range or gap>main.range or E.GetHealth(u)<=damage(main,u)
        or not main.pending and Combat.executable(main,main.unit.ability_by_name[W]) and rules.can_cast_ability(main.unit)
        or a.pos:Distance2D(main.pos)<160 then return false end
    local s=spell(a,W)
    if not s then return false end
    local route=Engine.duo.route(main)
    if not route or Combat.inTransit(a,u) then return false end
    local r,duration=fieldSize(s.ref)
    local reach=math.max(0,s:range()-8)
    local point=math.max(0,s:point())
    if a.ttl>0 and a.ttl<=point+delayOut()+0.06 then return false end
    local goal=Engine.duo.forwardField(main,a,route,r,r,false)
    if not goal then return false end
    if goal:Distance2D(a.pos)>reach then
        goal=toward(a.pos,goal,reach)
        if goal:Distance2D(main.pos)>r*0.85 or goal:Distance2D(route.aim)>=route.projected
            or not clear(main.pos,goal) or not Combat.pushPath(main.pos,goal) then return false end
    end
    for _,z in ipairs(session.fields) do
        if z.ends>now+point+0.04 and (z.pos:Distance2D(main.pos)<=z.r or goal:Distance2D(z.pos)<math.min(z.r,r)) then return false end
    end
    a.fieldAttempt=now
    return sendField(a,s,goal,r,duration,point,main)
end
function Engine.duo.earlyField(a)
    local u=a.target
    if not m.fastField() or not a.profile.spells(W) or a.fieldAttempt==now or not Combat.executable(a,a.unit.ability_by_name[W])
        or a.defense and a.defense.barrier or protected(u) or has(u,"modifier_invulnerable")
        or not N.IsKillable(u) or N.IsChannellingAbility(u) or a.protectAt==now then return false end
    local d=a.pos:Distance2D(pos(u))
    if d>a.range+145 or d<=a.range and E.GetHealth(u)<=damage(a,u)
        or Engine.duo.windingUp(a,u,d) or not Combat.canOpen(a,d) then return false end
    local route=Engine.duo.route(a)
    local fleeing=route and route.rate>50 or route==false and N.IsRunning(u)
    if fleeing and d>a.range*0.83 and a.profile.spells(Q)
        and not has(u,"modifier_arc_warden_flux") and not (a.partner and a.partner.pending
        and a.partner.pending.target==u and a.partner.pending.effect=="modifier_arc_warden_flux")
        and Engine.duo.flux(a,u) then return true end
    if route==false or not route and d>a.range then return false end
    if field(a) then a.landedFor=nil return true end
    return false
end
function Engine.duo.fight(a,u)
    if not safeTarget(u) then return stop(a,"Нет обзора") end
    local d=a.pos:Distance2D(pos(u))
    focus.distance=d
    if d>math.max(2400,a.range+1400) and not volley(a) then return Engine.duo.approach(a,u) end
    local barrier=a.defense and a.defense.barrier
    if barrier then
        if barrier=="immune" and m.timedSpark() and a.profile.spells(F) and not Combat.waitInvis(a) and not Engine.duo.windingUp(a,u,d) then
            local ab=a.unit.ability_by_name[F]
            local left=math.min(Combat.remaining(u,"modifier_black_king_bar_immune"),Combat.remaining(u,"modifier_item_black_king_bar_immune"))
            if ab and left>0 and left<=armTime(ab)+(A.GetCastPoint(ab) or 0)+delayOut()-0.04
                and Engine.duo.spark(a,u,true) then return true end
        end
        if not Combat.waitInvis(a) and d<=a.range and a.profile.spells(W) and field(a) then return true end
        if barrier=="aeon" then
            local ab=a.unit.ability_by_name[F]
            local remaining=Combat.remaining(u,"modifier_item_aeon_disk_buff")
            if ab and remaining>0 and remaining<=armTime(ab)+(A.GetCastPoint(ab) or 0)+delayOut()
                and a.profile.spells(F) and not Combat.waitInvis(a) and Engine.duo.spark(a,u) then return true end
            return stop(a,"Aeon Disk")
        end
        if barrier=="reflect" and not Combat.waitInvis(a) and a.profile.spells(F) and Engine.duo.spark(a,u) then return true end
        return Engine.duo.strike(a,u)
    end
    if (session.links[u] or -math.huge)>now and N.IsLinkensProtected and N.IsLinkensProtected(u) then
        return Engine.duo.strike(a,u)
    end
    if not Combat.canOpen(a,d) then
        local remain=focus:invul_duration(true) or 0
        local ab=a.unit.ability_by_name[F]
        if ab and remain>0 and remain<=armTime(ab)+A.GetCastPoint(ab)
            and a.profile.spells(F) and Engine.duo.spark(a,u) then return true end
        if a==clone and d>a.range and not protected(u) and remain>0 then return Engine.duo.approach(a,u) end
        if remain<=0 and Combat.availableEnemy(u) and not has(u,"modifier_item_aeon_disk_buff")
            and Combat.canAttack(a.ref,u) and not Combat.waitInvis(a) then
            return Engine.duo.strike(a,u)
        end
        return stop(a,"Защита цели")
    end
    if Combat.waitInvis(a) then return Engine.duo.strike(a,u) end
    if Combat.thorn(a,u,true) then return true end
    if N.IsAttacking(a.ref) and Engine.duo.windingUp(a,u,d) then a.action="Атака" return true end
    local lastHit=d<=a.range and E.GetHealth(u)<=damage(a,u) and Combat.canAttack(a.ref,u)
    if m.finish() and (a==clone or m.adaptive() and Engine.duo.dagonEnabled()) and not protected(u) and not Combat.etherealFlying(u) and not (lastHit and not N.IsRunning(u)
        and (not a.nextAttack or now>=a.nextAttack)) then
        local ab=dagon(a)
        if ab and (not session.dagon or session.dagon.target~=u or now>=session.dagon.expires)
            and d<=Combat.itemReach(a,ab) and rules.predict_magic_damage and rules.predict_magic_damage(u,a.ref,special(ab,"damage"),0)>=E.GetHealth(u)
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
    if not probing and not disable and not N.IsChannellingAbility(u) and a.profile.pike()==3 then
        local controlled=m.chain() and ((session.holds[u] or -math.huge)>now or Combat.heldTime(u)>0.1)
        if not controlled and d<=a.range and not inField(a.ref) and pike(a,u,false) then return true end
    end
    if session.dagon and session.dagon.target==u and now<session.dagon.expires then return Engine.duo.strike(a,u) end
    if #items.items_list>0 and rules.can_cast_item(a.unit) then
        local watch={}
        for id in pairs(controlItems) do
            if items.items_list_by_name[id] and (m.chain() or id=="item_sheepstick") then watch[id]=ready(a,id) end
        end
        local blade=m.ethereal() and items.items_list_by_name[ETHEREAL] and ready(a,ETHEREAL)
        if items.do_items(a.unit,true) then
            if blade and (Combat.inFlight(blade) or A.IsInAbilityPhase(blade) or (A.GetCooldown(blade) or 0)>0) then
                local speed=special(blade,"projectile_speed")
                local flight=d/(speed>100 and speed or 1275)
                session.ethereal[u]=now+Combat.impactTime(a,u,ETHEREAL,blade)+flight+0.12
            end
            for id,ab in pairs(watch) do
                if Combat.inFlight(ab) or A.IsInAbilityPhase(ab) or (A.GetCooldown(ab) or 0)>0 then
                    Combat.reserveHold(a,u,id,ab)
                    break
                end
            end
            a.action,a.orders,a.walk="Предмет",{},nil
            return true
        end
    end
    if a.mode~="escort" and summons and summons.do_units_combo and not session.sentUnits
        and not (m.images() and (next(session.images) or next(session.casts))) then
        session.sentUnits=true
        summons.do_units_combo()
    end
    local selected=a.profile.spells
    if a==clone and m.kite() and a.shot==u and now<a.nextAttack and d<a.range*0.4 and N.IsAttacking(u) then
        return Engine.duo.strike(a,u)
    end
    local opening=selected(Q) and (N.IsRunning(u) or N.IsChannellingAbility(u))
    if opening and Engine.duo.flux(a,u) then return true end
    if selected(W) and d<=a.range and N.IsAttacking(u) and N.IsRanged(u) and field(a) then return true end
    for _,id in ipairs(selected()) do
        if id==Q and not opening and Engine.duo.flux(a,u) or id==F and Engine.duo.spark(a,u) or id==W and d<=a.range and field(a) then return true end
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
    local mode=m.travel() and m.tpMode() or 1
    if mode==2 then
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
    if not force and a.refresh and now<a.refresh and a.strategy==m.lane() then return end
    local interval=a.ttl>0 and a.ttl<2 and 0.15 or a.camp and a.camp.target and 0.38 or 0.24
    a.refresh,a.strategy=now+interval,m.lane()
    a.destinations,a.monsters,a.waves,a.localWaves={},{},{},{}
    local radius=math.max(1850,a.range+480)+320
    local escort=a.mode=="escort"
    local towers,localSeen={},escort and {}
    local function collect(u,isTower)
        if not u or localSeen and localSeen[u] or not alive(u) or E.IsDormant(u) or N.IsWaitingToSpawn(u) then return end
        if localSeen then localSeen[u]=true end
        local team=E.GetTeamNum(u)
        if team==hero.team then
            if escort or not a.tpReady or towers[u] then return end
            local creep=N.IsLaneCreep(u)
            if creep and a.tpBoots or not creep and (isTower or E.GetClassName(u)=="C_DOTA_BaseNPC_Tower") then
                if not creep then towers[u]=true end
                a.destinations[#a.destinations+1]={u=u,creep=creep}
            end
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
    local hp=E.GetHealth(u)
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
    local health=E.GetHealth(u)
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
            if rank<score and Combat.pushPath(a.pos,p) and not Combat.waveBlocked(a,p) and (d<=a.reach or a.tpReady) and (a.strategy==3 or d<3600 and p:Distance2D(home)>a.pos:Distance2D(home)-550)
                and creepHealth(a,u,d)>0 and not near(u,950,true) then best,score=u,rank end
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
    local left=E.GetHealth(u)
    local untilTime=now+(a.tpTime or 3.6)
    for _,h in ipairs(list) do
        if h.land>now and h.land<=untilTime then left=left-h.hit end
    end
    return left>math.max(1,E.GetMaxHealth(u)*(creep and 0.26 or 0.12))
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
    local style=m.landing()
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
    local saving=speed(a.ref)*(a.tpTime or 3.6)
    if a.tpMode==2 then
        if not session.cursorAvailable then return false end
        local cursor=Input.GetWorldCursorPos()
        if not cursor then return false end
        local direct=a.pos:Distance2D(cursor)
        if direct<=saving then return false end
        local radius=m.tpRadius()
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
        if a.pos:Distance2D(pos(victim))<=a.range and (not a.objective or E.GetHealth(victim)<=damage(a,victim)) then return false end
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
function Combat.waveSpark(a,pack,minimum)
    local s=spell(a,F)
    if not s or (a.unit.mana or 0)-(A.GetManaCost(s.ref) or 0)<Engine.push.budget(a) then return false end
    local delay=armTime(s.ref)+s:point()+delayOut()
    if a.ttl>0 and a.ttl<=delay then return false end
    local radius=special(s.ref,"radius")
    if radius<=0 then radius=375 end
    local reach=math.max(0,s:range()-8)
    local coords={}
    local lead=math.min(2,delay)*m.sparkLead()/100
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
                coords[#coords+1]=p
            end
        end
    end
    if #coords<minimum then return false end
    local best,min,center=minimum-1,math.huge,nil
    for _,p in ipairs(coords) do
        local d=a.pos:Distance2D(p)
        if d<=reach+radius*0.45 then
            local q=d>reach and toward(a.pos,p,reach) or p
            if d<=reach or clear(p,q) then
                local hits,spread=0,0
                for _,other in ipairs(coords) do
                    local gap=q:Distance2D(other)
                    if gap<=radius then hits,spread=hits+1,spread+gap*gap end
                end
                if hits>=minimum and (hits>best or hits==best and spread<min) then
                    center,best,min=q,hits,spread
                end
            end
        end
    end
    return center and castAt(a,s,center,"Искра") or false
end
function Engine.push.budget(a)
    local reserve=m.reserve()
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
    if not tp or (a.unit.mana or 0)<(A.GetManaCost(tp) or 0)+m.reserve() then return false end
    local q=pos(u)
    local destination=q
    if N.IsRunning(u) and not N.IsChannellingAbility(u) then
        local prediction=Combat.predict(a,u,1.35,0)
        if prediction and q:Distance2D(prediction)<710 and clear(q,prediction) then destination=prediction end
    end
    local walk=Engine.push.arrive(a,destination)
    local channel=a.tpTime
    if walk<channel+m.tpGain() then return false end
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
        if eta+m.tpGain()>walk or a.ttl>0 and a.ttl<=eta+1.5 then return end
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
    if a~=clone or a.mode~="lane" or jungle or a.dist<=1050 or a.ttl>0 and a.ttl<2
        or not m.clear("item_manta") or a.profile.manta()==2 or a.profile.manta()==4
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
        if count<m.waveSize() then return false end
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
    local d=a.pos:Distance2D(pos(victim))
    local remaining=E.GetHealth(victim)
    if siege and session.hits[victim] then remaining=Engine.push.forecast(victim,Engine.push.attackTime(a,victim,d)-0.05) end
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
    if Engine.push.manta(a,pack,victim,siege,jungle) then return true end
    local function enough(ab) return validRef(ab) and (a.unit.mana or 0)-(A.GetManaCost(ab) or 0)>=Engine.push.budget(a) end
    local function countInRange(radius)
        local count=0
        for _,v in ipairs(pack) do
            if seen(v) and a.pos:Distance2D(pos(v))<=radius and Engine.push.forecast(v,0.55)>0 then count=count+1 end
        end
        return count
    end
    for _,id in ipairs(m.clear()) do
        if id=="item_hand_of_midas" and not siege then
            local ab=ready(a,id)
            if ab and enough(ab) then
                local best,size=nil,0
                for _,v in ipairs(pack) do
                    if seen(v) and (a.midasVictim~=v or now>=a.midasUntil) and not Combat.guardedBuilding(v)
                        and a.pos:Distance2D(pos(v))<=Combat.itemReach(a,ab) and E.GetMaxHealth(v)>size
                        and Engine.push.forecast(v,Combat.impactTime(a,v,id,ab)+0.06)>0
                        and not (N.IsAncient and N.IsAncient(v)) then best,size=v,E.GetMaxHealth(v) end
                end
                if best and use(a,ab,best,"Мидас") then
                    a.midasVictim,a.midasUntil=best,now+0.45
                    return true
                end
            end
        elseif id==W and (siege or #pack>=5 and countInRange(a.range)>=5) then
            local ab=a.unit.ability_by_name[W]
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
function Engine.push.forest(a,goal,nearby,leash)
    if (not leash and (not m.forest() or a.dist<1120)) or (a.ttl>0 and a.ttl<0.32) then
        a.camp=nil
        return false
    end
    local direct=a.pos:Distance2D(goal)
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
        if a.unreachable and now<a.unreachable.untilTime and p:Distance2D(a.unreachable.p)<510 then return math.huge end
        local reach=scout and 120 or math.max(0,a.range-85)
        local walk=math.max(0,d-reach)
        local extra=leash and 0 or walk+toward(a.pos,p,walk):Distance2D(goal)-direct
        if hazard(p) or d>1850 or not leash and extra>m.extra() or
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
            local lethal=dist<=a.range and E.GetHealth(u)<=damage(a,u)
            local score=E.GetHealth(u)+math.max(0,dist-a.range)*4-(u==c.target and 250 or 0)-(lethal and 3000 or 0)
            if score<min then best,min=u,score end
        end
    end
    local d=a.pos:Distance2D(c.p)
    if best then
        local left=a.pos:Distance2D(pos(best))
        if c.target~=best or not c.last or E.GetHealth(best)<c.last or left<c.distance-35 then
            c.progress,c.distance,c.last=now,left,E.GetHealth(best)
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
    if not f or session.noEstimate or not N.GetMinDamage or not N.GetBonusDamage then return attackDamage(src,u) end
    local cache=session.estimates
    if not cache or now>=session.estimateUntil then
        cache={}
        session.estimates,session.estimateUntil=cache,now+0.1
    end
    local row=cache[src]
    if not row then row={} cache[src]=row end
    if row[u]~=nil then return row[u] end
    local base=(N.GetMinDamage(src) or 0)+(N.GetBonusDamage(src) or 0)
    local ok,value=pcall(f,u,src,base,0,0,false,false,false)
    if not ok or type(value)~="number" or value~=value then
        if not ok then session.noEstimate=true end
        value=attackDamage(src,u)
    end
    row[u]=math.max(0,value)
    return row[u]
end
function Combat.power(u,other)
    local period=N.GetSecondsPerAttack and N.GetSecondsPerAttack(u,false) or 1
    local rate=math.max(1,Combat.physical(u,other))/math.max(0.2,period or 1)
    return math.max(1,E.GetHealth(u))*rate
end
function Combat.atWave(a,p)
    if not a.waveCheck or now>=a.waveCheck or a.waveOrigin:Distance2D(a.pos)>275 then
        local list={}
        local function collect(units)
            for _,unit in pairs(units or {}) do
                if seen(unit) and N.IsLaneCreep(unit) and not N.IsWaitingToSpawn(unit) then
                    list[#list+1]=unit
                end
            end
        end
        collect(E.GetUnitsInRadius(a.ref,1900,FOE,false))
        collect(E.GetUnitsInRadius(a.ref,1900,ALLY,false))
        if #list==0 and NPCs and NPCs.InRadius then collect(NPCs.InRadius(a.pos,1900,hero.team,Enum.TeamType.TEAM_BOTH or FOE)) end
        a.waveCheck,a.waveOrigin,a.fightCreeps=now+0.15,Combat.snapshot(a.pos),list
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
function Combat.finishTime(a,u,d)
    local hit=Combat.physical(a.ref,u)
    if hit<=0 then return math.huge end
    local hp=E.GetHealth(u)
    local walk=math.max(0,d-a.range)/speed(a.ref)
    if a==clone and d>a.reach and d<=Engine.duo.reach(a) then walk=0.16+delayOut() end
    local cycle=math.max(0.2,N.GetSecondsPerAttack and N.GetSecondsPerAttack(a.ref,false) or 1)
    local swing=N.GetAttackAnimationTime and N.GetAttackAnimationTime(a.ref) or 0.3
    local flight=N.GetAttackProjectileSpeed and N.GetAttackProjectileSpeed(a.ref) or 0
    local first=math.max(walk,(a.nextAttack or now)-now)+swing+delayOut()+math.min(d,a.range)/(flight>0 and flight or 900)
    for _,s in ipairs(session.shots) do
        if s.target==u and s.land>now and s.land<=now+first then
            hp=hp-s.damage
            if hp<=0 then return 0 end
        end
    end
    return first+math.max(0,math.ceil(hp/hit)-1)*cycle
end
function Combat.arrival(sample,point,r)
    if not sample.vx or now-sample.at>0.14 or sample.turnUntil and now<sample.turnUntil then return end
    local dx,dy=point.x-sample.x,point.y-sample.y
    local d2=dx*dx+dy*dy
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
    for u,weight in pairs(group) do
        if Combat.heldTime(u)>0.45 then weight=weight*0.7 end
        pressure=pressure+Combat.power(u,a.ref)*weight
    end
    local strength=Combat.power(a.ref,best)+Engine.push.support(a,best)
    if alive(main.ref) and main.pos:Distance2D(p)<=main.range and Combat.canAttack(main.ref,best) then
        strength=strength+Combat.power(main.ref,best)*0.7
    end
    if not protected(best) and (Combat.controlTime(a,best,"item_sheepstick")<math.huge
        or Combat.controlTime(a,best,THORN)<math.huge) then strength=strength*1.35 end
    if a.target==best then strength=strength*1.15 end
    local finish=dist<=a.range and E.GetHealth(best)<=Combat.physical(a.ref,best) and Combat.canAttack(a.ref,best)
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
    if not hostile(u) or not a.pos or a.pos:Distance2D(pos(u))>m.retaliateRange() then return end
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
    local limit=math.min(m.retaliateRange(),Engine.duo.reach(a))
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
                    local health=E.GetHealth(u)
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
    local style=m.landing()
    local force=tp and (a.tpReady~=tp or a.tpMode~=mode or a.landingStyle~=style or a.hadBoots~=a.tpBoots)
    a.landingStyle,a.hadBoots=style,a.tpBoots
    a.tpReady,a.tpMode=tp,mode
    local old=a.refresh
    scan(a,force)
    if old~=a.refresh or force then a.route=nil end
end
function Engine.push.planRoute(a,tp,mode)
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
function Combat.defended(a,u,p)
    local cached=a.waveDanger
    if cached and now<cached.untilTime and p:Distance2D(cached.p)<120 then return cached.blocked end
    local blocked=near(u,950,true)
    a.waveDanger={p=Vector(p.x,p.y,p.z),untilTime=now+0.12,blocked=blocked}
    return blocked
end
function Combat.baseHold(a,label)
    a.camp,a.route,a.objective,a.waveFocus,a.waveEdge,a.walk=nil,nil,nil,nil,nil,nil
    return stop(a,label,true)
end
function Engine.push.lane(a)
    local well=Combat.enemyWell()
    local depth=a.pos:Distance2D(well)
    if depth<1450 then
        a.route,a.camp,a.objective=nil,nil,nil
        local exit=toward(well,depth>50 and a.pos or Combat.homeWell(),1750)
        return move(a,exit,"К линии")
    end
    local tp,mode=Engine.push.travelItem(a),a.pin and a.pin+2 or m.tpMode()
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
    local reachable=math.min(limit,a.reach)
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
                if d>1600 and d<=reachable and a.waveFocus~=u and (not anchor or anchor:Distance2D(p)>900) then return end
                if bestKill then return end
            elseif d<=a.range and not Combat.canAttack(a.ref,u) then return end
            local health=creepHealth(a,u,d)
            if health<=0 then return end
            local kill=d<=a.range and health<=damage(a,u)
            local rank=health+math.max(0,d-a.range)*5-(kill and 3000 or 0)+(d>a.range and 900 or 0)
                -((current==u or a.waveFocus==u) and 160 or 0)-(N.IsRanged(u) and 55 or 0)
            if d<=close or d<=1600 and a.unit.ability_by_name[F] then pack[#pack+1]=u end
            if rank<score and (d<=close or not Combat.defended(a,u,p)) then best,score,bestKill=u,rank,kill end
        elseif d<=close or depth<3800 and E.GetClassName(u)=="C_DOTA_BaseNPC_Tower" then
            if d>a.range and not Combat.pushPath(a.pos,toward(p,a.pos,a.range-65)) then return end
            if d<=a.range and not Combat.canAttack(a.ref,u) then fortified=true return end
            local rank=d+(d>a.range and 500 or 0)-(current==u and 130 or 0)
            if rank<buildingScore then building,buildingScore=u,rank end
        end
    end
    local nearby=E.GetUnitsInRadius(a.ref,limit,FOE,false) or {}
    for _,u in pairs(nearby) do consider(u) end
    for _,u in ipairs(a.towers) do consider(u) end
    if validRef(session.ancient) then consider(session.ancient) end
    if NPCs.InRadius and (depth<3800 or not best and (not building or m.priority()~=2)) then
        if not a.localScan or now>=a.localScan or not a.localOrigin or a.pos:Distance2D(a.localOrigin)>175 then
            a.localScan,a.localOrigin=now+0.12,Vector(a.pos.x,a.pos.y,a.pos.z)
            a.localUnits=NPCs.InRadius(a.pos,limit,hero.team,Enum.TeamType.TEAM_BOTH or FOE) or {}
        end
        for _,u in pairs(a.localUnits) do consider(u) end
    end
    if ancient and (not building or a.pos:Distance2D(pos(ancient))<=a.range) then
        building=ancient
        if m.priority()~=3 then best=nil end
    end
    if not best and (not building or m.priority()==3) then
        if not scanned then Combat.routeScan(a,tp,mode) scanned=true end
        for _,u in ipairs(a.localWaves) do consider(u) end
    end
    if best and a.pos:Distance2D(pos(best))>a.range and (fortified or ancient) then best=nil end
    if building and best then
        local priority=m.priority()
        local gap=a.pos:Distance2D(pos(building))
        local finish=m.finishTower() and gap<=a.range and Engine.push.forecast(building,Engine.push.attackTime(a,building,gap)-0.05)<=damage(a,building)
        if priority==2 or priority==1 and (not bestKill or finish) and a.pos:Distance2D(pos(building))<=a.range then best=nil end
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
    if mode==1 and Engine.push.autoTravel(a,tp) then return true end
    if not Combat.pushPath(a.pos,goal) then
        if depth<=1750 then return Combat.baseHold(a,"У базы") end
        goal=toward(a.pos,goal,depth-1650)
    end
    if (not a.pin or project(a.pos,a.pin,a.pin).gap<1400) and Engine.push.forest(a,goal,nearby) then return true end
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
        or a.pending and now<a.pending.untilTime and validRef(a.pending.ref) and (A.GetCooldown(a.pending.ref) or 0)<=0 then return math.huge end
    local fallback
    for _,id in ipairs(list) do
        local hard=id=="item_sheepstick" or id=="item_abyssal_blade"
        if hard or allowSilence and (id==THORN or id=="item_orchid") then
            local ab=ready(a,id)
            if ab and d<=Combat.itemReach(a,ab) and not Combat.waitInvis(a) then
                local t=Combat.impactTime(a,u,id,ab)
                if hard then return t end
                fallback=t+0.07
            end
        end
    end
    return fallback or math.huge
end
function Combat.fluxReady(a,u)
    if a.volley or a.teleport or N.IsChannellingAbility(a.ref) or not a.profile.spells(Q) then return false end
    local ab=spell(a,Q)
    if not ab or a.pos:Distance2D(pos(u))>ab:range() or Combat.waitInvis(a) then return false end
    for _,id in ipairs(a.profile.items.linkbreaker_items()) do if id==Q then return true end end
    return false
end
function Combat.controlTime(a,u,item)
    if a.teleport or a.volley or N.IsChannellingAbility(a.ref) or a.pending and now<a.pending.untilTime
        and not a.pending.applied and validRef(a.pending.ref) and (A.GetCooldown(a.pending.ref) or 0)<=0 then return math.huge end
    if Combat.selectedItem(a,item) then
        local ab=ready(a,item)
        if ab and a.pos:Distance2D(pos(u))<=Combat.itemReach(a,ab) and not Combat.waitInvis(a) then
            return Combat.impactTime(a,u,item,ab)
        end
    end
    return math.huge
end
function Combat.doubleFirst(u)
    if not u or clone.target~=u or clone.mode~="battle" or clone.longChase or Combat.helping(clone) then return false end
    if m.link() and N.IsLinkensProtected and N.IsLinkensProtected(u) then
        return (session.links[u] or -math.huge)<=now and not Combat.fluxReady(main,u) and Combat.fluxReady(clone,u)
    end
    if m.adaptive() and m.tpHex() and m.quick() and has(u,"modifier_teleporting") and not protected(u) then
        local first=Combat.controlTime(main,u,"item_sheepstick")
        local second=Combat.controlTime(clone,u,"item_sheepstick")
        if first~=second then return second<first end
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
            if q and clone.pos:Distance2D(pos(u))<=q:range() and not Combat.waitInvis(clone) then return true end
        end
    end
    if m.burst() and not has(u,SILENCE) and not protected(u) and not reflect(u)
        and (session.hard[u] or -math.huge)<=now and not has(u,"modifier_sheepstick_debuff") and not has(u,"modifier_lion_voodoo") then
        local hex="item_sheepstick"
        local h1,h2=Combat.controlTime(main,u,hex),Combat.controlTime(clone,u,hex)
        if h2<math.huge and h1==math.huge and Combat.controlTime(main,u,THORN)<math.huge then return true end
        if h1<math.huge and h2<math.huge then
            local b1,b2=Combat.controlTime(main,u,THORN),Combat.controlTime(clone,u,THORN)
            if b1<math.huge or b2<math.huge then return math.max(h2,b1)<math.max(h1,b2) end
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
    if first==math.huge and not interrupt and m.selection()~=4 and not session.lock then return false end
    return second+0.035<first
end
function Combat.score(a,u,d,partner)
    local hp=E.GetHealth(u)
    local hit=d<=a.range and Combat.canAttack(a.ref,u)
    local finishing=hit and hp<=Combat.physical(a.ref,u)
    local interrupt=(N.IsChannellingAbility(u) or m.adaptive() and m.tpHex() and has(u,"modifier_teleporting")) and m.quick() and not protected(u)
        and (Combat.opener(a,u,true)<math.huge or partner and Combat.opener(partner,u,true)<math.huge)
    local cost=math.max(0,d-a.range)+d*0.16+math.min(400,hp*0.2)
    if hit then cost=cost-145 end
    if a.target==u then
        cost=cost-110
        if Engine.duo.windingUp(a,u,d) then cost=cost-2400 end
    end
    if m.adaptive() then
        if has(u,"modifier_item_aeon_disk_buff") or has(u,"modifier_manta_phase") then cost=cost+3200 end
        if partner and alive(partner.ref) and partner.pos:Distance2D(pos(u))<=partner.range then
            cost=cost-130
            if hit and damage(a,u)+damage(partner,u)>=hp then cost=cost-380 end
        end
        if a.target==u and not finishing and (has(u,SILENCE) or (session.hard[u] or -math.huge)>now) then cost=cost-295 end
    end
    if finishing then cost=cost-1800 end
    if interrupt then cost=cost-5200 end
    if m.adaptive() and not interrupt and #session.shots>0 and Combat.shotComing(u) then
        cost=cost+6000
    end
    return cost
end
function Combat.distant(a)
    if a.farAt==now then return a.far end
    local mode=m.selection()
    local limit=m.comboRange()
    if mode==3 or mode==5 or mode==6 then
        local cursor=Input.GetWorldCursorPos()
        if cursor then
            local edge=a.pos:Distance2D(cursor)+m.cursorRadius()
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
    if Input.GetNearestHeroToCursor then add(Input.GetNearestHeroToCursor(hero.team,FOE)) end
    a.farAt,a.far=now,list
    return list
end
local function choose(a,partner)
    local mode=m.selection()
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
            and (owner==a or a.pos:Distance2D(pos(v))<=m.comboRange()) then return v end
    end
    local radius=cursor and m.cursorRadius() or nil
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
        if mode==2 then score=E.GetHealth(u)
        elseif mode==4 then
            if has(u,"modifier_invulnerable") and not holding then return end
            score=Combat.score(a,u,d,partner)
            if holding then score=score-540 end
            if a.target==u then oldScore=score end
        elseif cursor then
            score=cursor:Distance2D(p)
            if score>radius then return end
        end
        if reflect(u) then blocked=blocked or u return end
        if score<min or score==min and (d<nearDist or d==nearDist and best and E.GetIndex and E.GetIndex(u)<E.GetIndex(best)) then
            best,min,nearDist=u,score,d
        end
    end
    if mode==2 or cursor and a.pos:Distance2D(cursor)+radius>1650 then
        for _,v in ipairs(Combat.distant(a)) do consider(v) end
    else
        for _,v in ipairs(a.enemies) do consider(v) end
        if not best then
            for _,v in ipairs(Combat.distant(a)) do consider(v) end
        end
    end
    local v=volley(a)
    if v and a.pos:Distance2D(pos(v))>1650 and a.volley.confirmed then consider(v) end
    if mode==4 and best then return Engine.duo.holdFocus(a,best,min,oldScore) end
    return best or blocked
end
local function escortTarget()
    if not m.guard() or Combat.helping(clone) then return nil end
    local radius=m.guardRadius()
    local best,min,blocked=nil,math.huge,nil
    for _,u in ipairs(main.enemies) do
        if safeTarget(u) and N.IsKillable(u) then
            local p=pos(u)
            local distance=main.pos:Distance2D(p)
            if distance<=radius and clone.pos:Distance2D(p)<=Engine.duo.reach(clone) then
                local score=distance-(clone.mode=="escort" and clone.target==u and 75 or 0)
                if main.attacker==u and now<main.attackerUntil then score=score-radius end
                if N.IsChannellingAbility(u) and not protected(u) then score=score-radius*0.8 end
                if clone.pos:Distance2D(p)<=clone.range and E.GetHealth(u)<=damage(clone,u) then score=score-160 end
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
    local mode=m.selection()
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
    local cursor=mode==3 and Input.GetWorldCursorPos() or nil
    if t.mode~=mode or mode==3 and (not cursor or cursor:Distance2D(t.p)>m.cursorRadius()) then
        a.trace=nil
        return
    end
    if now-t.at>3 or not alive(t.ref) or seen(t.ref) then t.done=true return end
    if t.lead and a.pos:Distance2D(t.p)<230 then return t.lead end
    return t.p
end
function Engine.commit(a,mode,target,dropTarget)
    Combat.observe(a,target)
    if a.target~=target then
        if a.volley and a.volley.target~=target then a.volley=nil end
        a.hexTarget,a.hexSeen,a.pathFailure,a.altCast=nil,nil,nil,nil
        a.focusStart=target and now or nil
        a.follow,a.strategyName=nil,nil
        a.landedFor,a.aimAt=nil,nil
        if target then a.camp,a.nextCamp,a.refresh=nil,nil,nil end
        a.disengage,a.walk,a.flank,a.stepShot,a.progress=nil,nil,nil,nil,nil
        for _,z in ipairs(session.fields) do
            if z.second and (z.caster==a.ref or z.partner==a.ref) then z.second=nil end
        end
    end
    if a.mode~=mode then
        a.siegeWave,a.escortProbe,a.atHero=nil,nil,nil
        a.arrived,a.nextCamp=nil,nil
        a.walk,a.turn,a.progress=nil,nil,nil
        a.camp,a.refresh,a.route,a.disengage=nil,nil,nil,nil
        a.objective,a.waveSample,a.localScan,a.localUnits=nil,nil,nil,nil
        a.waveFocus,a.waveEdge,a.waveSkip,a.waveDanger=nil,nil,nil,nil
        if mode=="manual" then
            if (a==main or not session.manual) and a.orders.kind and a.orders.kind~="stop"
                and (a==clone or dropTarget or a.orders.target and not safeTarget(a.orders.target)) then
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
    if a.profile.pike()==1 then return end
    return ready(a,PIKE) or ready(a,"item_force_staff")
end
function Combat.allyReach(a,ab)
    local reach=special(ab,"cast_range_ally")
    if reach<400 then reach=550 end
    return reach+(N.GetCastRangeBonus and N.GetCastRangeBonus(a.ref) or 0)
end
function Combat.escape(a)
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
        local length=special(tool,"push_length")
        if length<300 or length>900 then length=600 end
        local q=ground(main.pos+dir:Scaled(length))
        local gain=dist-q:Distance2D(home)
        local away=not main.threat or q:Distance2D(pos(main.threat))>main.dist+160
        if gain>length*0.58 and (away or gain>length*0.8) and landing(main,q)
            and (not GridNav or not GridNav.IsTraversable or GridNav.IsTraversable(q))
            and Combat.pushHero(a,tool,state) then return true end
    end
    if a==main then
        if moving or session.force then a.action="Спасение" return true end
        if wait and dist>650 and dir and ground(main.pos+dir:Scaled(600)):Distance2D(home)<dist-360 and now-state.start<1.35 then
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
function Engine.duo.dagonEnabled()
    for _,id in ipairs(items.items_list) do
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
    if session.windowUnit==u and session.windowAt==now then return session.window end
    session.windowUnit,session.windowAt,session.window=u,now,nil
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
    local r=s:special_value("radius") or 0
    local offset=math.min(240,(r>0 and r or 375)*0.58)
    local source=alive(main.ref) and main.pos or a.pos
    if p:Distance2D(source)<50 then source=a.pos end
    local dx,dy=p.x-source.x,p.y-source.y
    local length=math.max(1,p:Distance2D(source))
    local function point(x,y)
        local q=ground(Vector(p.x+x*offset/length,p.y+y*offset/length,p.z))
        if a.pos:Distance2D(q)<=s:range()-8 and clear(p,q) and Combat.pushPath(p,q)
            and (not GridNav or not GridNav.IsTraversable or GridNav.IsTraversable(q)) then return q end
    end
    return point(dx,dy) or point(-dy,dx) or point(dy,-dx) or p
end
function Engine.duo.prepareExit(a,u,w)
    local p=pos(u)
    local gap=a.pos:Distance2D(p)
    local s=a.profile.spells(F) and spell(a,F)
    if s and not Combat.waitInvis(a) and not volley(a) then
        local turn=Combat.faceTime(a,p)
        local impact=armTime(s.ref)+s:point()+delayOut()+math.min(0.35,turn)
        if w.left<=impact+0.035 and gap<=s:range()-4 and Combat.pushPath(a.pos,p) then
            local latest=session.exitSpark
            if (not latest or latest.u~=u or latest.owner~=a.ref or now>=latest.expires)
                and castAt(a,s,Engine.duo.exitPoint(a,u,s,p,latest),"К выходу") then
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
    if not old or not nextUnit or nextUnit==old or not oldScore or not m.adaptive() or not m.sustained()
        or not a.focusStart or now-a.focusStart>0.62 or not Combat.availableEnemy(old) or reflect(old)
        or has(old,"modifier_item_aeon_disk_buff") or N.IsChannellingAbility(nextUnit) then return nextUnit end
    local nextGap=a.pos:Distance2D(pos(nextUnit))
    if nextGap<=a.range and E.GetHealth(nextUnit)<=damage(a,nextUnit) and Combat.canAttack(a.ref,nextUnit) then return nextUnit end
    if a.pos:Distance2D(pos(old))>a.range+335 and nextGap<=a.range then return nextUnit end
    local margin=215*(1-(now-a.focusStart)/0.62)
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
        or N.IsChannellingAbility(u) or m.sparkLead()==0 then return p end
    if p:Distance2D(last.p)>r*0.85 then return p end
    local actual=pos(u)
    local d=p:Distance2D(actual)
    if d<30 then return p end
    local behind=toward(p,actual,math.min(r*1.04,d))
    if behind:Distance2D(last.p)>=r*0.65 and clear(p,behind) then return behind end
    local ahead=toward(actual,p,d+r*0.87)
    if clear(p,ahead) and Combat.pushPath(actual,ahead) then return ahead end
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
    local h=E.GetHealth(u)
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
    local delay=armTime(s.ref)+s:point()+delayOut()
    if a.ttl>0 and a.ttl<delay then return false end
    local length=math.min(440,t.p:Distance2D(t.lead)*(delay+age)/0.42*m.sparkLead()/100)
    local p=walkableLead(t.p,t.lead,length)
    if not p or not clear(t.p,p) or not Combat.pushPath(t.p,p) or a.pos:Distance2D(p)>s:range()-8 then return false end
    if session.trap and session.trap.untilTime>now and session.trap.p:Distance2D(p)<295 then return false end
    for _,zone in pairs(session.sparks) do
        if zone.timeout>now+delay and zone.pos:Distance2D(p)<zone.r*0.8 then return false end
    end
    if not castAt(a,s,p,"Разведка искрой") then return false end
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
    if (session.hard[u] or -math.huge)>now or left<=delayOut()+0.04 then
        if d<=a.range then return attack(a,u,"Атака") end
        a.action="Телепорт цели"
        return true
    end
    local id="item_sheepstick"
    local impact=Combat.controlTime(a,u,id)
    if impact==math.huge then return false end
    local turn=Combat.faceTime(a,pos(u))
    impact=impact+math.max(0,turn+delayOut()-0.35)
    if left<=impact+0.04 then
        if d<=a.range then return attack(a,u,"Атака") end
        a.action="Телепорт цели"
        return true
    end
    local ab=ready(a,id)
    if not ab or not use(a,ab,u,"Сбить ТП") then return false end
    Combat.reserveHold(a,u,id,ab)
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
            local best,limit=nil,Engine.push.arrive(a,main.pos)-m.tpGain()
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
        or session.lock or m.selection()==6 or m.selection()==5 or m.selection()==3 or a.follow
        or N.IsChannellingAbility(u) or volley(a) or Combat.waitInvis(a) or #a.enemies<2
        or a.pos:Distance2D(pos(u))>a.range+150 or E.GetHealth(u)<=damage(a,u)*2 then return false end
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
        Combat.reserveHold(a,best,id,ab)
        return true
    end
    return false
end
function Engine.duo.control(a,u)
    if Combat.breakLink(a,u) then return true end
    if a.follow then
        local nextCast=a.follow
        if nextCast.u~=u or now>nextCast.untilTime or has(u,SILENCE) or not m.burst() or not a.thornEnabled then
            a.follow=nil
        elseif not Combat.waitInvis(a) and Combat.canOpen(a,a.pos:Distance2D(pos(u))) and Combat.thorn(a,u,false) then
            return true
        end
    end
    if N.IsChannellingAbility(u) and Combat.openCombo(a,u) then return true end
    if Engine.duo.interrupt(a,u) then return true end
    return Combat.adapt(a,u) or Combat.burst(a,u) or Combat.chainEnd(a,u) or Combat.openCombo(a,u)
end

function Engine.decide(a)
    local locked=busy(a)
    if locked then
        a.walk=nil
        if a.teleport or has(a.ref,"modifier_teleporting") then a.action=a.teleport and a.teleport.combo and "ТП к цели" or a.teleport and a.teleport.rally and "ТП к герою" or "Телепорт"
        elseif N.IsChannellingAbility(a.ref) then a.action="Применение" end
        return
    end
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
        if a==main and not alive(clone.ref) and summon(a.target) then return end
        if Engine.push.join(a,a.target) then return end
        return Engine.duo.approach(a,a.target)
    end
    if active then
        a.strategyName=Combat.classify(a)
        a.validCombo=nil
        Combat.setItems(a,a.target)
    end
    if Combat.dispel(a,active) then return end
    if active and not (a==clone and Combat.helping(a)) and Combat.immunity(a) then return end
    if not rules.can_combo(a.unit) then a.action,a.walk="Контроль",nil return end
    if a==clone and alive(main.ref) and Combat.helping(a) and rescue(a,main) then return end
    if a==clone and not session.escape and m.emergency() and alive(main.ref) and hp(main.ref)<38 and danger(main)
        and (session.pushed~=main.threat or now>=session.pushEnd) and not volley(a) and rescue(a,main) then return end
    if a.mode=="rally" then return Engine.push.rally(a) end
    if active and not Combat.helping(a) and Engine.duo.tpStop(a,a.target) then return end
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
    if active and m.adaptive() and not Combat.helping(a) and not N.IsChannellingAbility(a.target) and not protected(a.target) then
        if #session.shots>0 and Combat.shotComing(a.target) then
            a.action="Выстрел"
            return
        end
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
    end
    if active and not Combat.helping(a) and not Combat.waitInvis(a) and not volley(a)
        and not (a.defense and a.defense.barrier) and not (a.landedFor==a.target and now<a.landUntil) then
        local u=a.target
        local p=pos(u)
        local d=a.pos:Distance2D(p)
        if (d>a.range or #session.fields>0) and not Engine.duo.windingUp(a,u,d)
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
    if (a.mode=="battle" or a.mode=="escort") and active and not Combat.helping(a) and not Combat.waitInvis(a) and not volley(a) then
        local partner=a==main and clone or main
        local waiting=m.fieldMode()==3 and clone.joined and alive(partner.ref) and partner.target==a.target
            and partner.pending and partner.pending.landing and now<partner.pending.untilTime
            and partner.pos:Distance2D(partner.pending.origin)<100
        if waiting then a.fieldAttempt=now
        elseif coverOriginal(a) then return end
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
    if not heldThreat and not (a==clone and active and (a.autofight or not alive(main.ref) or a.counter and a.counter.u==a.target) and a.mode=="battle") and a.mode~="lane" and danger(a) and a.profile.pike()~=1 and not volley(a) then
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
    if a.mode=="regroup" then return stop(a,"Поиск цели",true) end
    if a.mode=="search" then
        if Engine.duo.fog(a) then return end
        if a.lastSearch~=a.searchPoint then a.arrived,a.lastSearch=nil,a.searchPoint end
        if a.pos:Distance2D(a.searchPoint)<=65 then a.arrived=true end
        if a.arrived then return stop(a,"Нет обзора") end
        return move(a,a.searchPoint,"Поиск")
    end
    if a==main and not alive(clone.ref) and (session.spawnRequested or session.request or a.target)
        and summon(session.request or a.target) then return end
    if a.mode=="escort" and not a.target then
        if not alive(main.ref) then return stop(a,"Нет героя") end
        local gap=a.pos:Distance2D(main.pos)
        if a.rejoin then
            if gap>425 then return move(a,toward(a.pos,main.pos,gap-300),"К герою") end
            a.rejoin=nil
            return stop(a,"Рядом",true)
        end
        local leash=m.escortFarm() and m.escortRadius() or nil
        local returning=a.orders.label=="К герою" and gap>math.min(425,(leash or 650)-70)
        local farm=leash and not Combat.helping(a) and main.dist>m.guardRadius()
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
        return Engine.duo.fight(a,a.target)
    end
    if a.mode=="lane" then return Engine.push.lane(a) end
    if a.mode=="cursor" then
        local p=Input.GetWorldCursorPos()
        if p then return move(a,p,"Курсор") end
        if alive(main.ref) and a.pos:Distance2D(main.pos)>600 then return move(a,main.pos,"К герою") end
        return stop(a,"Нет курсора")
    end
    a.action="Вручную"
end
function Engine.squad.units(w,visit)
    if NPCs and NPCs.InRadius then
        for _,v in pairs(NPCs.InRadius(w.pos,780,hero.team,ALLY,false,true) or {}) do visit(v) end
    end
    if alive(w.source) and E.GetUnitsInRadius then
        for _,v in pairs(E.GetUnitsInRadius(w.source,780,ALLY,false) or {}) do visit(v) end
    end
    if Heroes and Heroes.GetAll then
        for _,v in pairs(Combat.heroes()) do
            if alive(v) and E.IsSameTeam(v,hero.ref) and pos(v):Distance2D(w.pos)<780 then visit(v) end
        end
    end
end
function Engine.squad.begin(a,ab,before)
    local t=Data.curtime
    a.mantaAt=t
    if not m.images() then return end
    local prev=session.casts[a.ref]
    if prev and t-prev.at<0.42 and not before then return prev end
    local p=a.pos or pos(a.ref)
    local w={at=t,source=a.ref,item=ab,pos=Vector(p.x,p.y,p.z),count=0,scan=t,
        clock=Combat.clock(t),
        push=a.mode=="lane",lane=a.fixedLane or a.track}
    if before then
        w.old={}
        Engine.squad.units(w,function(v) if alive(v) and N.IsIllusion(v) then w.old[v]=true end end)
    end
    session.casts[a.ref]=w
    return w
end
function Engine.squad.owned(u)
    if u==hero.ref or u==clone.ref or not alive(u) or not E.IsSameTeam(u,hero.ref)
        or N.GetUnitName(u)~=HERO or not N.IsIllusion(u) then return false end
    local pid=Player.GetPlayerID and hero.player_ref and Player.GetPlayerID(hero.player_ref)
    if not pid or pid<0 then return false end
    if E.IsControllableByPlayer then return E.IsControllableByPlayer(u,pid) end
    if N.IsControllableByPlayer then return N.IsControllableByPlayer(u,pid) end
    return E.GetPlayerOwnerID and E.GetPlayerOwnerID(u)==pid
end
function Engine.squad.attach(u,mod)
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
        local fresh=seenAt and seenAt>=w.at-0.09 or created and created>=-0.09 and created<=1.35
            or w.old and not w.old[u] and age<=0.9 and (caster==src or item and item==w.item or not caster and d<465)
        if fresh and age>=-0.05 and age<=1.35 and w.count<2 and d<760 and (not caster or caster==src)
            and not (w.old and w.old[u]) and (not created or created>=-0.15) then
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
    if not m.images() or session.images[u] or session.births[u]==false or not alive(u)
        or not E.IsSameTeam(u,hero.ref) or N.GetUnitName(u)~=HERO or u==hero.ref or u==clone.ref then return end
    local src=Modifier.GetCaster and Modifier.GetCaster(mod)
    local ab=Modifier.GetAbility and Modifier.GetAbility(mod)
    local a=src and (src==clone.ref and clone or src==main.ref and main)
    if a and not session.casts[src] and validRef(ab) and itemName(ab)=="item_manta" then Engine.squad.begin(a,ab) end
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
        local score=d+(wave and 0 or siege and (m.priority()==2 and -1550 or 690) or 2300)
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
    if i.point and i.target==target and i.kind==kind and (now<i.next or
        (N.IsRunning(i.ref) or advance and N.IsAttacking(i.ref)) and
        (i.point:Distance2D(q)<115 or advance and p:Distance2D(i.point)>280)) then return true end
    if not clear(p,q) then
        local endPoint=walkableLead(p,q,math.min(780,p:Distance2D(q)))
        if endPoint:Distance2D(p)>150 and clear(p,endPoint) then q=endPoint
        else
            local step
            if GridNav and GridNav.BuildPath then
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
            if not step then i.retryAt=now+0.14 return false end
            q=step
        end
    end
    if not order(i,kind,nil,q) then i.retryAt=now+0.1 return false end
    i.point,i.kind,i.next,i.target=Combat.snapshot(q),kind,now+0.22,target
    return true
end
function Engine.squad.act(i,a,target,fighting)
    local u,p=i.ref,i.pos
    if target then
        local d=p:Distance2D(pos(target))
        local r=rules.get_attack_range and rules.get_attack_range(u) or a and a.range or 625
        if r<100 then r=625 end
        if i.target==target and not i.point then
            local attacking=N.IsAttacking(u) and (not N.GetAttackTarget or N.GetAttackTarget(u)==target)
            if attacking and d<=r+35 or now<i.next and (d<=r+35 or now<i.next-0.33) then return end
        end
        if d<=r and Combat.canAttack(u,target) then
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
        Engine.squad.move(i,point,false,target)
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
        if now-w.at>1.35 or w.count>=2 then casts[src]=nil
        elseif now>=w.scan then
            w.scan=now+(now-w.at<0.45 and 0.065 or 0.15)
            Engine.squad.units(w,Engine.squad.attach)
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
        local ok,err=pcall(Engine.squad.command,i,single,claimed)
        if not ok then
            i.retryAt=now+0.15
            if not session.notices[err] then report(err) session.notices[err]=true end
        end
    end
end
function Engine.execute(a)
    if a==clone then
        rules.override_ui,rules.override_my_data=m.double.items,copy
        if a.target~=focus.ref then setFocus(a.target) end
    end
    local pendingStop=a.stopWhenIdle
    a.stopWhenIdle=nil
    Engine.decide(a)
    if pendingStop and a.mode=="manual" and not (a==clone and session.manual) and a.action=="Вручную"
        and not a.orders.kind and not a.pending and not Combat.helping(a) and not N.IsChannellingAbility(a.ref) then
        stop(a,"Вручную",true)
    end
end
local function guarded(a)
    session.issuing=true
    local dev=session.telemetry
    local started=dev and dev.clock and dev.clock()
    local ok,err=pcall(Engine.execute,a)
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
    if not ok then
        a.action="Ошибка"
        if not session.notices[err] then report(err) session.notices[err]=true end
    end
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
    session.lock,session.presses,session.request=nil,nil,nil
end
function Combat.pickLock(a,solo)
    local old=session.lock
    local current=old and old.u
    local used=old and old.solo==solo and old.used or {}
    local cursor=Input.GetWorldCursorPos()
    local radius=m.cursorRadius()
    local best,min,other,alt=nil,math.huge,nil,math.huge
    local list=Combat.distant(a)
    for _,v in ipairs(list) do
        if safeTarget(v) and N.IsKillable(v) and not reflect(v) and not has(v,"modifier_invulnerable") then
            local p=pos(v)
            local d=a.pos:Distance2D(p)
            local gap=cursor and cursor:Distance2D(p) or math.huge
            if (gap<=radius or d<=m.comboRange()) and (not old or old.solo~=solo or v~=current) then
                local score=gap<=radius and gap or radius+d
                if score<alt then other,alt=v,score end
                if not used[v] and score<min then best,min=v,score end
            end
        end
    end
    if not best and other then best,used=other,{} end
    if not best then return end
    used[best]=true
    if old and not old.solo and solo then session.released=true end
    if a==main and not solo then main.cancelSearch=nil end
    session.lock={u=best,solo=solo,used=used,seen=now,leash=math.max(m.comboRange(),a.pos:Distance2D(pos(best)))+500,
        waiting=solo and a==main and now+1.6 or nil}
    session.manual,session.block=nil,nil
    if main.volley and main.volley.target~=best and not solo then main.volley=nil end
    if clone.volley and clone.volley.target~=best and (solo or m.help()) then clone.volley=nil end
end
function Combat.lockInput(both,solo,live,heroAlive,keyboard)
    local presses=session.presses
    session.presses=nil
    local selection=m.selection()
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
    if not alive(u) or a==main and not heroAlive or lock.solo and not live and (not lock.waiting or now>lock.waiting) then
        Combat.release()
        return false,false
    end
    if not seen(u) then
        if now-lock.seen>3 or lock.waiting then Combat.release() return false,false end
        return not lock.solo,lock.solo,nil
    end
    if not safeTarget(u) or not N.IsKillable(u) and not Engine.duo.window(u) or a.pos:Distance2D(pos(u))>lock.leash then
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
    if key==Enum.ButtonCode.KEY_MOUSE1 or key==Enum.ButtonCode.KEY_MOUSE2 then return true end
    local name=matches(m.main,key) and "main" or matches(m.clone,key) and "solo"
    if name then
        if m.selection()==5 then
            session.keyed=session.keyed or {}
            if not session.keyed[key] then
                session.keyed[key]=true
                session.presses=session.presses or {}
                session.presses[#session.presses+1]=name
            end
        end
        if m.selection()~=5 then
            session.taps=session.taps or {}
            session.taps[name]=Data.curtime
        end
        if m.exclusive() then held[key]=name return false end
    end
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
    if d<=a.range and E.GetHealth(u)<=damage(a,u) and Combat.canAttack(a.ref,u) then return "Добить" end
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
function Combat.shotComing(u)
    local total=0
    for i=#session.shots,1,-1 do
        local shot=session.shots[i]
        if now>=shot.land or not alive(shot.target) then table.remove(session.shots,i)
        elseif shot.target==u and shot.land-now<=0.32 then total=total+shot.damage end
    end
    return total>=E.GetHealth(u)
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
        and a.pos:Distance2D(pos(old))<=math.min(m.comboRange(),Engine.duo.reach(a))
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
    local delay=math.min(10,math.max(1,math.floor((tonumber(m.returnDelay()) or 5)+0.5)))
    return math.max(0,math.min(delay,a.manualAt+delay-t)),delay
end
function Combat.manualReturn(a,heroAlive,toggle)
    local idle=m.idle()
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
    if hero.ref~=session.owner or now and t<now then reset() end
    now=t
    session.frameTick=(session.frameTick or 0)+1
    session.enabled,session.sentUnits,session.request=true,false,nil
    session.checking,session.safe,session.visibility,session.barrierUnit=true,{},{},nil
    session.visibleAt,session.heroListAt=nil,nil
    if m.debug() then
        if not session.telemetry then session.telemetry={clock=os and os.clock,main=0,double=0,retries=0,history={}} end
    else session.telemetry=nil end
    if not session.cleanup or now>=session.cleanup then
        for ab,untilTime in pairs(main.retry) do if untilTime<=now then main.retry[ab]=nil end end
        for ab,untilTime in pairs(clone.retry) do if untilTime<=now then clone.retry[ab]=nil end end
        for i=#session.shots,1,-1 do
            local shot=session.shots[i]
            if now>=shot.land or not alive(shot.target) then table.remove(session.shots,i) end
        end
        for u,v in pairs(session.marks) do
            if not alive(u) or v.expires and now>=v.expires then session.marks[u]=nil
            elseif v.active and seen(u) and not has(u,SILENCE) then Combat.markEvent(u,false) end
        end
        for u,t in pairs(session.ethereal) do if now>=t or not alive(u) then session.ethereal[u]=nil end end
        for u,s in pairs(session.defenses) do if not s.at or now-s.at>3 or not alive(u) then session.defenses[u]=nil end end
        for u,hits in pairs(session.hits) do
            for i=#hits,1,-1 do if now>=hits[i].land then table.remove(hits,i) end end
            if #hits==0 or not alive(u) then session.hits[u]=nil end
        end
        for u,t in pairs(session.holds) do if now>=t or not alive(u) then session.holds[u]=nil end end
        for u,t in pairs(session.hard) do if now>=t or not alive(u) then session.hard[u]=nil end end
        for u,t in pairs(session.links) do if now>=t or not alive(u) then session.links[u]=nil end end
        session.cleanup=now+2
    end
    local live=discover()
    local heroAlive=alive(hero.ref)
    if heroAlive then prepare(main) else main.ref=hero.ref end
    if live then
        prepare(clone)
        Engine.push.watch()
        clone.reach=attackReach(clone)
    end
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
    local deathMode=m.afterDeath()
    if heroAlive and session.wasAlive==false and live and deathMode==1 and m.keepBattle() and clone.mode=="battle" then
        session.finishEnemy,session.finishDeadline=clone.target,now+3
    end
    frame.handoff=nil
    if session.yieldMain then
        local handoff=session.handoff
        if not heroAlive or keyboard and not both then session.yieldMain=nil end
        local cursor=handoff and m.selection()==3 and Input.GetWorldCursorPos()
        if handoff and live and heroAlive and both and not solo and m.help() and m.adaptive() and m.passCombo()
            and handoff.owner==clone.ref and not session.manual and not session.block
            and m.selection()==handoff.selection and safeTarget(handoff.u)
            and (N.IsKillable(handoff.u) or Engine.duo.window(handoff.u))
            and clone.pos:Distance2D(pos(handoff.u))<=m.comboRange()
            and (m.selection()~=3 or cursor and cursor:Distance2D(pos(handoff.u))<=m.cursorRadius()) then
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
        main=actor(hero,m.hero)
        main.ref=hero.ref
        session.force,session.escape,session.handoff,session.yieldMain=nil,nil,nil,nil
        session.spawnRequested,session.finishEnemy=nil,nil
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
        session.auto=not session.auto
        session.manual,session.block,session.paused=nil,nil,not session.auto
        if session.auto and not live then
            if heroAlive and m.spawn() and spell(main,D) then
                session.spawnRequested=true
                session.spawnDeadline=now+1.5
            else session.auto=false end
        else session.spawnRequested=nil end
    end
    if live then session.spawnRequested=nil
    elseif session.spawnRequested and now>session.spawnDeadline then session.spawnRequested,session.auto=nil,false end
    session.explicitCombo=not not (solo or both and m.help())
    local rally=m.rally:down()
    if not rally then session.rallyBlocked=nil end
    frame.rally=live and heroAlive and keyboard and rally and not session.rallyBlocked and not toggle
        and not (comboHeld or solo or both or frame.handoff or session.lock or session.saving or Combat.helping(clone))
    if live and session.cursorAvailable and m.pin:down_once() and not session.manual and not session.saving
        and not clone.teleport and (session.auto or m.idle()==2 and not session.paused or not heroAlive and deathMode~=3) then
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
    setFocus(u)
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
        local independent=shared and not u and not main.searchPoint and not session.lock and m.selection()~=3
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
        local emptyMode=not heroAlive and deathMode==1 and "regroup" or m.selection()==3 and not clone.trace and "cursor" or "manual"
        Engine.offer(intent,90,solo,emptyMode,nil,"Нет цели")
        Engine.offer(intent,85,attacker,"battle",attacker,"Ответ")
        Engine.offer(intent,80,session.deathTarget,"battle",session.deathTarget,"После смерти")
        Engine.offer(intent,78,Engine.duo.afterRevive(frame),"battle",session.finishEnemy,"Дожать")
        Engine.offer(intent,75,not heroAlive and session.fightUntil and now<session.fightUntil,"regroup",nil,"Поиск")
        if intent.rank==0 and push then
            local duel
            if not (both and m.help() and not u and m.selection()==3) then duel=Engine.push.duelTarget(clone) end
            Engine.offer(intent,60,duel,"battle",duel,"Автобой")
            Engine.offer(intent,50,true,"lane",nil,"Пуш")
        end
        Engine.offer(intent,40,shared and not u,m.selection()==3 and not main.trace and "cursor" or "manual",nil,"Нет цели")
        if intent.rank==0 and idle==1 and heroAlive and not session.paused then
            local guardTarget
            if not both and not clone.rejoin then guardTarget=escortTarget() end
            Engine.offer(intent,30,true,"escort",guardTarget,"Рядом")
        end
        Engine.offer(intent,10,true,"manual",nil,"Вручную")
        clone.autofight=push and (intent.rank==60 or intent.rank==85)
        clone.intent=intent.reason
        Engine.commit(clone,intent.mode,intent.target)
    end
    frame.target=u
end
function Engine.offer(intent,priority,when,mode,target,reason)
    if when and priority>intent.rank then
        intent.rank,intent.mode,intent.target,intent.reason=priority,mode,target,reason
    end
end
function Engine.dispatch(frame)
    local live,heroAlive,u=frame.live,frame.heroAlive,frame.target
    if heroAlive and (main.target or main.partner or main.longChase or main.strategyName) then Combat.prepareFight(main) end
    if live and (clone.target or clone.partner or clone.longChase or clone.strategyName) then Combat.prepareFight(clone) end
    local rescueFirst=session.escape and not session.escape.free or Combat.helping(clone)
        or live and heroAlive and m.emergency() and hp(main.ref)<38 and danger(main) and not session.manual
    session.pairShot=live and heroAlive and not rescueFirst and Engine.duo.pair(u) or nil
    local first=live and heroAlive and (rescueFirst or Combat.doubleFirst(u))
    if live and heroAlive and clone.partner and not rescueFirst and not clone.longChase
        and (main.longChase or main.teleport or N.IsChannellingAbility(main.ref)) then first=true end
    if heroAlive and not first then guarded(main) end
    if live then
        local oldList,oldMap,oldBreaks=items.items_list,items.items_list_by_name,breaker.items_list
        guarded(clone)
        items.items_list,items.items_list_by_name,breaker.items_list=oldList,oldMap,oldBreaks
        if u~=focus.ref then setFocus(u) end
        if u then focus.distance=main.pos:Distance2D(pos(u)) end
        if first then guarded(main) end
    end
    if next(session.casts) or next(session.images) then
        session.issuing=true
        local ok,err=pcall(Engine.squad.update)
        session.issuing=false
        if not ok and not session.notices[err] then report(err) session.notices[err]=true end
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
        local spell=a.unit.ability_by_name[Q]
        local q=validRef(spell) and A.CanBeExecuted(spell) or "-"
        return string.format("%s d=%.0f action=%s gate=%s flux=%s pending=%s",N.GetUnitName(u) or "?",
            a.pos:Distance2D(pos(u)),a.action or "-",tostring(a.validCombo),tostring(q),
            p and validRef(p.ref) and itemName(p.ref) or "-")
    end
    report("combo mode="..tostring(m.selection()).." main="..status(main).." double="..status(clone))
end
function Engine.update()
    local frame=Engine.sense()
    if not frame then return end
    Engine.readInput(frame)
    Engine.plan(frame)
    Engine.dispatch(frame)
    session.checking,session.visibility=false,nil
    if session.telemetry then Engine.traceCombo(frame) end
end

local font,icons
local colors={
    shadow=Color(1,5,12,175),ink=Color(10,17,29,235),slot=Color(30,43,61,230),
    white=Color(245,249,255,255),dim=Color(166,187,209,255),mint=Color(90,238,199,255),
    gold=Color(255,200,112,255),red=Color(255,118,116,255),blue=Color(127,192,255,255),
    purple=Color(195,164,255,255),shade=Color(3,10,20,155),edge=Color(68,86,111,205)
}
local modes={
    rally={"СБОР","",colors.blue},
    regroup={"БОЙ","",colors.gold},search={"ПОИСК","",colors.blue},forest={"ЛЕС","",colors.mint},
    escort={"РЯДОМ","",colors.blue},battle={"КОМБО","",colors.gold},lane={"ПУШ","",colors.mint},
    manual={"РУЧНОЙ","",colors.dim},cursor={"КУРСОР","",colors.blue}
}
local badges={["Лес"]="",["Разведка"]="",["Осада"]="",["Телепорт"]="",["Обход"]="",["Добивание"]=""}
local art={["Сбить ТП"]="item_sheepstick",["Разведка искрой"]=F,["К герою"]=D,["ТП к герою"]="item_tpscroll",["Атака"]=D,["Пуш"]=D,["Волна"]=D,["ТП к цели"]="item_tpscroll",["К выходу"]=F,["Сбить каст"]="item_sheepstick",["Залп"]=D,["Щит крипу"]="item_mjollnir",["Блинк"]="item_blink",["Сбить Linken’s"]=Q,["BKB"]="item_black_king_bar",["Hex"]="item_sheepstick",["Abyssal"]="item_abyssal_blade",["Atos"]="item_rod_of_atos",
    ["Manta"]="item_manta",["Очищение"]="item_manta",["Satanic"]="item_satanic",["Orchid"]="item_orchid",["Blade Mail"]="item_blade_mail",["Поле"]=W,["Искра"]=F,["Поток"]=Q,["Пика"]=PIKE,["Рывок"]=PIKE,["Серия"]=PIKE,["Мидас"]="item_hand_of_midas",
    ["Дагон"]="item_dagon_5",["Bloodthorn"]=THORN,["Телепорт"]="item_travel_boots"}
local spellRow={Q,W,F,D}
local waiting={"ДВОЙНИК","",colors.blue}
function Engine.hud.summonStatus()
    local ult=hero.ability_by_name and hero.ability_by_name[D]
    if not validRef(ult) or A.GetLevel and A.GetLevel(ult)==0 then return "Не изучен","–",0,colors.dim end
    local cd=A.GetCooldown(ult) or 0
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
Engine.hud.size={w=260,h=100,battle=134,header=46,other=40,gap=5}
Engine.hud.palette={{70,167,245},{158,71,255},{255,42,61},{14,211,183},{255,86,164},{111,125,148}}
function Engine.hud.panelTheme()
    local value,glass,choice=m.transparency(),m.glass(),m.palette()
    local shine=glass and m.sheen() or 0
    local color=Engine.hud.palette[choice]
    local r,g,b
    if choice==7 then r,g,b=m.red(),m.green(),m.blue()
    else color=color or Engine.hud.palette[1] r,g,b=color[1],color[2],color[3] end
    if panel.alpha~=value or panel.glass~=glass or panel.sheen~=shine or panel.r~=r or panel.g~=g or panel.b~=b then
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
        local base=math.min(0.36,74/math.max(1,0.22*r+0.69*g+0.09*b))
        local glow=shine/100
        panel.theme={
            base=hue(base,5,255),start=hue(base*(1+0.37*glow),5+10*glow,255),
            horizon=hue(base,5,255),low=hue(base-0.09*glow,5,255),finish=hue(base*(1+0.32*glow),5+7*glow,255),
            slot=hue(0.09,3,155),chip=hue(0.38,154,66),tray=hue(0.06,2,154),
            rim=hue(0.28,172,glass and 101 or 42),empty=hue(0.32,130,38),
            white=gloss(0,255,255),sky=gloss(0.12,223,74),lit=gloss(0.39,154,222),
            fade=tint(255,255,255,0),shine=gloss(0.07,235,156),
            top=gloss(0.24,192,163),bottom=gloss(0.54,115,137),
            clock=hue(0.52,98,77),urgent=tint(252,95,101,134),flash=gloss(0.17,211,92),
            glassText=ink(0.15,211),ice=ink(0.4,153),accent=ink(0.57,106),
            shadow=tint(2,5,14,60),soft=tint(2,4,14,30),pool=gloss(0.85,35,90),
            reflection=gloss(0.26,180,46),shade=gloss(0.04,3,77)
        }
    end
    panel.glint=glass and m.glint()
    panel.shine=glass and shine>0 and value<100 and R.gradient~=nil and not panel.flat
    return panel.theme
end
function Engine.hud.wash(x,y,w,h,r,c1,c2,c3,c4,base)
    if w<=0 or h<=0 then return end
    local p,q=Vec2(x,y),Vec2(x+w,y+h)
    r=math.max(0,math.min(r,h*0.5,w*0.5))
    if R.gradient and not panel.flat then
        local ok,result=pcall(R.gradient,p,q,c1,c2,c3,c4,r,0)
        if ok and result~=false then return end
        panel.flat=true
    end
    R.filled_rect(p,q,base or c1,r)
end
function Engine.hud.lens(x,y,w,h,r,k,large)
    if panel.alpha==100 or w<=0 or h<=0 then return end
    local t=panel.theme
    local wash=Engine.hud.wash
    r=math.min(w*0.5,h*0.5,r)
    local b=math.min(r,math.max(0.85,k))
    local l=w-2*r
    if large and l>0 then
        wash(x+r,y+h,l,4*k,2*k,t.shadow,t.shadow,t.fade,t.fade,t.soft)
    end
    if not panel.glass or not panel.shine then
        R.filled_rect(Vec2(x,y),Vec2(x+w,y+h),t.base,r)
        return
    end
    wash(x,y,w,h,r,t.start,t.horizon,t.low,t.finish,t.base)
    local pos=panel.light or 0.35
    local cap=math.min(h*0.53,large and 43*k or 22*k)
    wash(x+b,y+b,w-2*b,cap,r-b,t.sky,t.reflection,t.fade,t.fade,t.fade)
    wash(x+b,y+h-cap-b,w-2*b,cap,r-b,t.fade,t.fade,t.shade,t.pool,t.fade)
    if l<=0 then return end
    if not large then
        wash(x+r,y,l,b,0,t.top,t.fade,t.top,t.fade,t.rim)
        wash(x+r,y+h-b,l,b,0,t.fade,t.bottom,t.fade,t.bottom,t.rim)
        return
    end
    local beam=math.min(61*k,l*0.38)
    local dx=math.max(0,l-2*beam)*pos
    local cx=x+r+beam+dx
    wash(x+r,y,l,b,0,t.lit,t.reflection,t.lit,t.reflection,t.rim)
    wash(cx-beam,y,beam,b,0,t.fade,t.white,t.fade,t.white,t.fade)
    wash(cx,y,beam,b,0,t.white,t.fade,t.white,t.fade,t.fade)
    wash(cx-beam,y+b,beam,9*k,0,t.fade,t.sky,t.fade,t.fade,t.fade)
    wash(cx,y+b,beam,9*k,0,t.sky,t.fade,t.fade,t.fade,t.fade)
    wash(x+r,y+h-b,l,b,0,t.reflection,t.lit,t.reflection,t.lit,t.rim)
    local tail=x+r+l-beam-dx
    wash(tail-beam,y+h-5*b,beam,5*b,0,t.fade,t.fade,t.fade,t.bottom,t.fade)
    wash(tail,y+h-5*b,beam,5*b,0,t.fade,t.fade,t.bottom,t.fade,t.fade)
    wash(x,y+r,b,h-2*r,0,t.top,t.top,t.fade,t.fade,t.fade)
    wash(x+w-b,y+r,b,h-2*r,0,t.fade,t.fade,t.bottom,t.bottom,t.fade)
    local line=Render and Render.Line or R.line
    if line and w>200*k then
        local curve=Engine.hud.curve
        if not curve then
            curve={}
            for j=0,6 do
                local angle=j*math.pi/12
                curve[j]={x=math.cos(angle),y=math.sin(angle)}
            end
            Engine.hud.curve=curve
        end
        local r0=r-b*0.57
        local ax,ay,bx,by=x+r,y+r,x+w-r,y+h-r
        local a,d=Vec2(ax-r0,ay),Vec2(bx+r0,by)
        for j=1,6 do
            local q=curve[j]
            local u,v=Vec2(ax-r0*q.x,ay-r0*q.y),Vec2(bx+r0*q.x,by+r0*q.y)
            line(a,u,j<=1 and t.top or pos<0.44 and t.white or t.lit,b)
            line(d,v,j>=6 and t.lit or pos>0.56 and t.white or t.bottom,b)
            a,d=u,v
        end
    end
end
function Engine.hud.light(x,y,k)
    if not panel.shine or not panel.glint then panel.light,panel.lightAt=0.28,nil return end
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
    if m.dragX.set and m.dragY.set then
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
    local sx,sy=m.x(),m.y()
    local adjusted=panel.sx and (panel.sx~=sx or panel.sy~=sy)
    if not panel.x then
        local saved=db and db.arc_warden_drag
        if type(saved)=="table" and type(saved.x)=="number" and type(saved.y)=="number"
            and saved.x>=0 and saved.x<=1 and saved.y>=0 and saved.y<=1 then
            panel.x,panel.y=saved.x,saved.y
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
    if panel.active or not Engine.hud.overHeader(mx,my) or Input.IsInputCaptured and Input.IsInputCaptured() then return false end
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
    if not (Input.IsKeyDown and Enum.ButtonCode and Enum.ButtonCode.KEY_MOUSE1) then return x,y end
    local down=Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1,true)
    if down and not panel.down then Engine.hud.grabPanel(mx,my) end
    panel.down=down
    if not down then panel.captured=false end
    if panel.active then
        Engine.hud.movePanel(mx,my)
        if not down then Engine.hud.savePanel() end
    end
    return 2+panel.x*panel.dx,2+panel.y*panel.dy,Engine.hud.overHeader(mx,my)
end
Combat.ramps={}
function Combat.tone(r,g,b,a,r2,g2,b2)
    local tint=Color(r,g,b,a)
    local ramp={halo={},core={},hair={},dim=Color(r,g,b,105),rim=Color(r,g,b,52)}
    for i=0,32 do
        local f=i/32
        local x,y,z=math.floor(r+(r2-r)*f),math.floor(g+(g2-g)*f),math.floor(b+(b2-b)*f)
        local glow=4*f*(1-f)
        local function fade(c) return math.floor(c+(255-c)*0.46*glow) end
        ramp[i]=Color(fade(x),fade(y),fade(z),math.floor(199+55*glow))
        local light=0.16+0.69*f
        local function lift(c) return math.floor(c+(255-c)*light) end
        ramp.halo[i]=Color(r,g,b,math.floor(28+68*f))
        ramp.core[i]=Color(lift(r),lift(g),lift(b),math.floor(212+43*f))
        local function thread(c) return math.floor(c+(255-c)*(0.08+0.38*f*f)) end
        ramp.hair[i]=Color(thread(r),thread(g),thread(b),math.floor(106+144*f))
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
function Combat.pullRadius(ab)
    if not validRef(ab) then return 0 end
    return math.max(0,special(ab,"rune_pull_radius"))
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
    if not p then return end
    local t=Data.curtime
    local owner=caster==main.ref and main or clone
    if owner.pending and owner.pending.ref==ab and owner.pending.spell then owner.pending.applied=true end
    local start,ends=Combat.zoneTimes(mod,t,special(ab,"duration"),180)
    local radius=special(ab,"radius")
    session.orderedSparks=nil
    session.sparks[u]={pos=Vector(p.x,p.y,p.z),r=radius>0 and radius or 375,caster=caster,ab=ab,
        ends=ends,armed=start+armTime(ab),start=start,mod=mod,timeout=ends or t+180}
end
Combat.circle={}
function Combat.ring(z,r,outer)
    local key=outer and "orbit" or "points"
    local ring=z[key]
    if ring and ring.radius==r then return ring end
    local n=outer and 112 or 64
    local unit=Combat.circle[n]
    if not unit then
        unit={}
        for i=1,n do
            local angle=(i-1)*2*math.pi/n-math.pi*0.5
            unit[i]={x=math.cos(angle),y=math.sin(angle)}
        end
        Combat.circle[n]=unit
    end
    local p=z.pos
    ring={radius=r}
    for i,v in ipairs(unit) do ring[i]=Vector(p.x+r*v.x,p.y+r*v.y,p.z+10) end
    z[key]=ring
    return ring
end
function Combat.gradient(x,y,w,h,c1,c2,r)
    if w<=0 or h<=0 then return end
    local p,q=Vec2(x,y),Vec2(x+w,y+h)
    if R.gradient and not panel.flat then
        local ok,res=pcall(R.gradient,p,q,c1,c2,c1,c2,r,0)
        if ok and res~=false then return end
        panel.flat=true
    end
    R.filled_rect(p,q,c2,r)
end
function Combat.drawZones(k,screen,occupied)
    local sparks=next(session.sparks) and m.wraiths()
    local fields=#session.fields>0 and (m.domes() or m.runes())
    local previewAbility
    if Player.GetActiveAbility and hero.player_ref and not panel.active and m.previewZone() and not captured() then
        local ab=Player.GetActiveAbility(hero.player_ref)
        if validRef(ab) then
            local id=itemName(ab)
            if id==W and (m.domes() or m.runes()) or id==F and m.wraiths() then previewAbility=ab end
        end
    end
    if not (sparks or fields or previewAbility) then return end
    local line=Render and Render.Line or R.line
    local paint=Combat.zonePaint
    local t=Data.curtime
    local labels=occupied or {}
    local firstBadge=#labels+1
    local cooldowns,claims={},{}
    local style=m.ringStyle()
    local glass=panel.glass
    local phase=(not glass or panel.glint) and t*(style==2 and 0.94 or 0.6) or 0.85
    local ca,sa=math.cos(phase),math.sin(phase)
    local function arc(z,r,outer,tint,fraction)
        if not line or r<=0 then return end
        local points=Combat.ring(z,r,outer)
        local unit=Combat.circle[#points]
        local palette=Combat.ramps[tint]
        local weight=(outer and 1.65 or 2.05)*k
        local edge=#points*fraction
        local first,prev
        for i=1,#points+1 do
            local q,visible
            if i>#points then q=first else
                q,visible=points[i]:ToScreen()
                if not visible then q=nil end
                if i==1 then first=q end
            end
            if q and prev then
                if style==1 then
                    local v=unit[i-1]
                    local wave=ca*v.x+sa*v.y
                    local shade=math.floor(16.5+16*wave)
                    local streak=glass and math.max(0,1-7*math.abs(wave-0.48)) or 0
                    local color=streak>0 and palette.core[math.floor(16+16*streak)] or palette[shade]
                    line(prev,q,color,weight*(1.12-0.31*wave*wave+0.18*streak))
                elseif style==2 then
                    local v=unit[i-1]
                    local dot=ca*v.x+sa*v.y
                    local beam=dot*dot
                    beam=beam*beam*beam
                    local shade=math.floor(32*beam+0.5)
                    line(prev,q,palette.halo[shade],weight*(2.5+2.2*beam))
                    line(prev,q,palette.core[shade],weight*(0.78+0.46*beam))
                else
                    local left=edge-i+1.5
                    local coverage=fraction>=1 and 1 or math.min(1,math.max(0,0.5+left*0.34))
                    if left>2 and fraction<1 then coverage=0.76+0.24*math.max(0,1-(left-2)*0.075) end
                    local size=k*(outer and 1.05 or 1.18)
                    local peak=glass and fraction<1 and math.max(0,1-math.abs(left-0.8)*0.45) or 0
                    local color=peak>0 and palette.core[math.floor(16+peak*16)] or palette.hair[math.floor(coverage*32+0.5)]
                    line(prev,q,color,math.max(1,size*(0.78+0.22*coverage+0.4*peak)))
                end
            end
            prev=q
        end
    end
    local function badge(p,z,caption,tint,id,fraction)
        local cd=0
        if m.zoneCD() and z.ab and (z.caster==hero.ref or alive(z.caster)) and validRef(z.ab) then
            if not claims[z.ab] then
                if cooldowns[z.ab]==nil then cooldowns[z.ab]=A.GetCooldown(z.ab) or 0 end
                cd=cooldowns[z.ab]
            end
        end
        local compact=style==3
        local wide=caption:find("Руна",1,true) or caption:find("Активен",1,true)
        local h=(compact and 19 or style==1 and (cd>0 and 34 or 26) or cd>0 and 33 or 21)*k
        local w=(compact and ((wide and 80 or 61)+(cd>0 and 46 or 0)) or style==1 and (wide and 92 or 80) or 80)*k
        if caption:find("×",1,true) then w=w+24*k end
        local spacing=compact and 3*k or 5*k
        local x,y=p.x-w/2,math.max(1,p.y-h-16*k)
        if w>screen.x or h>screen.y then return end
        x=math.max(1,math.min(screen.x-w-1,x))
        local origin=y
        local below=false
        for i=1,#labels+2 do
            local hit
            for _,b in ipairs(labels) do
                if x<b.x+b.w+spacing and b.x<x+w+spacing and y<b.y+b.h+spacing and b.y<y+h+spacing then
                    hit=b break
                end
            end
            if not hit then break end
            y=below and hit.y+hit.h+spacing or hit.y-h-spacing
            if y<0 then below,y=true,origin+h+spacing end
            if i==#labels+2 then return end
        end
        if y<0 or y+h>=screen.y then return end
        if cd>0 then claims[z.ab]=true end
        labels[#labels+1]={x=x,y=y,h=h,w=w,caption=caption,tint=tint,id=id,fraction=fraction,cd=cd}
    end
    local function drawBadge(b)
        local x,y,h,w=b.x,b.y,b.h,b.w
        local caption,tint,id,fraction,cd=b.caption,b.tint,b.id,b.fraction,b.cd
        local ramp=Combat.ramps[tint]
        if style==1 then
            Engine.hud.lens(x,y,w,h,12*k,k,false)
            local cy=y+h*0.5-k
            R.filled_rect(Vec2(x+4*k,cy-10*k),Vec2(x+24*k,cy+10*k),ramp.dim,5*k)
            R.image(texture(id),Vec2(x+5*k,cy-9*k),Vec2(18*k,18*k),false,colors.white,4*k)
            local cx=x+(w+21*k)/2
            R.text(font,12*k,Vec2(cx,cy-(cd>0 and 5*k or 0)),caption,ramp[15],{true,true})
            if cd>0 then R.text(font,9*k,Vec2(cx,cy+6*k),"КД "..math.ceil(cd).."с",colors.dim,{true,true}) end
            local track=w-16*k
            local edge=track*fraction
            R.filled_rect(Vec2(x+8*k,y+h-3*k),Vec2(x+w-8*k,y+h-k),paint.cool,k)
            Combat.gradient(x+8*k,y+h-3*k,edge,2*k,ramp[32],ramp[0],k)
            return
        elseif style==3 then
            local cut=x+w-(cd>0 and 46*k or 0)
            Engine.hud.lens(x,y,cut-x,h,9*k,k,false)
            R.image(texture(id),Vec2(x+3*k,y+3*k),Vec2(13*k,13*k),false,colors.white,6*k)
            R.text(font,10*k,Vec2((x+cut+14*k)/2,y+h/2),caption,ramp.hair[32],{true,true})
            if cd>0 then
                R.filled_rect(Vec2(cut+2*k,y),Vec2(x+w,y+h),paint.cool,9*k)
                R.text(font,9*k,Vec2(cut+24*k,y+h/2),"КД "..math.ceil(cd).."с",colors.white,{true,true})
            end
            return
        end
        R.filled_rect(Vec2(x-2*k,y-2*k),Vec2(x+w+2*k,y+h+2*k),ramp.rim,8*k)
        Engine.hud.lens(x,y,w,h,10*k,k,false)
        local track=w-12*k
        R.filled_rect(Vec2(x+6*k,y+h-2*k),Vec2(x+w-6*k,y+h),ramp.dim,k)
        if fraction>0 then
            R.filled_rect(Vec2(x+6*k,y+h-2*k),Vec2(x+6*k+track*fraction,y+h),tint,k)
        end
        R.image(texture(id),Vec2(x+3*k,y+(h-16*k)/2),Vec2(16*k,16*k),false,colors.white,3*k)
        R.text(font,11*k,Vec2(x+w/2+9*k,y+10*k),caption,ramp.core[20],{true,true})
        if cd>0 then
            R.text(font,10*k,Vec2(x+w/2+9*k,y+23*k),"КД "..math.ceil(cd).."с",colors.dim,{true,true})
        end
    end
    local groups=sparks and m.stackZones() and {}
    local outlines=groups and {}
    local function zone(z,id,preview)
        local spark=id==F
        local center,shown=z.pos:ToScreen()
        if not shown and center then
            local pad=math.max(z.r,z.pull or 0)*math.max(1.6,screen.y/480)
            if center.x < -pad or center.x>screen.x+pad or center.y < -pad or center.y>screen.y+pad then return end
        end
        local left=z.ends and z.ends-t
        if left and left<=0 then return end
        local charging=z.armed and z.armed>t
        local fraction=left and math.min(1,left/math.max(0.01,z.ends-(z.start or z.sent))) or 1
        local tint=spark and (z.caster==hero.ref and paint.spark or paint.double) or (z.caster==hero.ref and paint.field or paint.echo)
        if charging then
            tint=paint.pull
            fraction=math.max(0,(t-z.start)/math.max(0.01,z.armed-z.start))
        elseif left and left<=2 then tint=paint.warn end
        if not spark and m.runes() and z.pull and z.pull>0 then arc(z,z.pull,true,paint.pull,fraction) end
        if spark and outlines and not preview then
            local duplicate
            for _,other in ipairs(outlines) do
                if z.caster==other.z.caster and z.r==other.z.r and z.pos:Distance2D(other.z.pos)<=8
                    and math.abs(z.pos.z-other.z.pos.z)<6 and other.charging==charging then
                    duplicate=other
                    break
                end
            end
            local at=charging and z.armed or z.ends or math.huge
            if not duplicate then
                outlines[#outlines+1]={z=z,tint=tint,fraction=fraction,at=at,charging=charging}
            elseif at<duplicate.at then
                duplicate.z,duplicate.tint,duplicate.fraction,duplicate.at=z,tint,fraction,at
            end
        elseif spark or m.domes() then arc(z,z.r,false,tint,fraction) end
        if not shown or not center then return end
        local caption
        if preview then
            if not spark and m.runes() and z.pull>0 then caption="Руна "..math.floor(z.pull)
            else caption="R "..math.floor(z.r) end
        elseif charging then caption=string.format("До %.1f",z.armed-t)
        elseif left then caption=left<5 and string.format("%.1fс",math.ceil(left*10-0.000001)/10) or math.ceil(left).."с"
        else caption="Активен" end
        if spark and groups and not preview then
            local at=charging and z.armed or z.ends or math.huge
            for _,g in ipairs(groups) do
                if g.z.caster==z.caster and g.anchor:Distance2D(z.pos)<135 then
                    g.n=g.n+1
                    if at<g.at then g.at,g.z,g.caption,g.tint,g.fraction=at,z,caption,tint,fraction end
                    return
                end
            end
            groups[#groups+1]={center=center,z=z,anchor=z.pos,caption=caption,tint=tint,fraction=fraction,at=at,n=1}
        else badge(center,z,caption,tint,id,fraction) end
    end
    if sparks then
        if not session.orderedSparks then
            local sparks={}
            for _,z in pairs(session.sparks) do sparks[#sparks+1]=z end
            if #sparks>1 then table.sort(sparks,function(a,b) return a.start>b.start end) end
            session.orderedSparks=sparks
        end
        for _,z in ipairs(session.orderedSparks) do zone(z,F) end
        if groups then
            for _,o in ipairs(outlines) do arc(o.z,o.z.r,false,o.tint,o.fraction) end
            for _,g in ipairs(groups) do
                local prefix=g.n>1 and ("×"..g.n.."  ") or ""
                badge(g.center,g.z,prefix..g.caption,g.tint,F,g.fraction)
            end
        end
    end
    if fields then
        for _,z in ipairs(session.fields) do if not z.pending then zone(z,W) end end
    end
    local function cursorZone()
        local ab=previewAbility
        if not ab or not Input.GetWorldCursorPos then return end
        local id=itemName(ab)
        local p=Input.GetWorldCursorPos()
        if not p then return end
        local r=special(ab,"radius")
        local caster=copy.ability_by_name and copy.ability_by_name[id]==ab and clone.ref or hero.ref
        zone({pos=p,r=r>0 and r or (id==F and 375 or 300),pull=id==W and Combat.pullRadius(ab) or 0,caster=caster},id,true)
    end
    cursorZone()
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
            if ab then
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
        if prev and itemName(prev)==id then ordinal=ordinal+1 end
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
                return "Hex + BT",colors.mint,Engine.hud.progress(u,id,hex),Engine.hud.progress(u,SILENCE,bt),hex,bt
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
function Engine.hud.draw()
    local live=clone.mode~=nil and alive(clone.ref)
    local show=Engine.hud.panelVisible(live)
    if not show then
        if panel.active then Engine.hud.savePanel() end
        panel.w,panel.session,panel.captured,panel.down=nil,nil,nil,nil
    end
    if not show and not (session.enabled and m.on() and R) then return end
    if not show and not session.lock and not (live and m.hud()) and not m.zones() and not m.debug() then return end
    if not font then
        font=R.font("MuseoSansEx",{"FONTFLAG_ANTIALIAS"})
        icons=R.font("FontAwesomeEx",{"FONTFLAG_ANTIALIAS"})
    end
    local screen=R.screen_size
    if not screen or not screen.x or not screen.y or screen.x<64 or screen.y<64 then return end
    if panel.gradient~=R.gradient then panel.gradient,panel.flat=R.gradient,nil end
    Engine.hud.panelTheme()
    local worldScale=math.max(0.75,screen.y/1080*m.scale()/100)
    local hudScale=math.min((screen.x-4)/264,(screen.y-4)/184,math.max(0.75,screen.y/1080)*m.panelSize()/100)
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
        for _,b in ipairs(occupied) do
            if x+ww+gap>b.x and b.x+b.w+gap>x and y+hh+gap>b.y and b.y+b.h+gap>y then
                if b.y-hh-gap>=3 then y=b.y-hh-gap
                elseif b.y+b.h+gap+hh<screen.y-4 then y=b.y+b.h+gap end
            end
        end
        return occupy(x,y,w,h)
    end
    local target=live and not Combat.helping(clone) and clone.target or nil
    if not safeTarget(target) then target=nil end
    local sz=Engine.hud.size
    local hPanel=target and sz.battle or sz.h
    local px,py,hover,extra
    if show then
        k=hudScale
        px,py,hover=Engine.hud.panelPosition(screen,k)
        Engine.hud.light(px,py,k)
        occupy(px,py,sz.w,hPanel)
        local comparison=m.compare()
        if live and alive(hero.ref) and comparison~=1 then
            local over=hover
            if comparison==2 and Input.GetCursorPos then
                local mx,my=panel.mx,panel.my
                over=mx and my and mx>=px and mx<=px+sz.w*k and my>=py and my<=py+hPanel*k
            end
            if comparison==4 or comparison==3 and target or comparison==2 and over and not panel.active then
                local need=sz.other+sz.gap
                if py+(hPanel+need+5)*k<=screen.y-2 then extra=hPanel+sz.gap
                elseif py>=need*k+2 then extra=-need end
                if extra then occupy(px,py+extra*k,sz.w,sz.other) end
            end
        end
    end
    k=worldScale
    local dev=session.telemetry
    if dev then
        local x,y=14*k,screen.y*0.34
        occupy(x,y,225,127)
        local title=dev.clock and string.format("Герой %.2f   Клон %.2f мс",dev.main,dev.double) or "История действий"
        Engine.hud.lens(x,y,225*k,127*k,15*k,k,true)
        R.text(font,12*k,Vec2(x+112*k,y+12*k),title,colors.mint,{true,true})
        R.text(font,11*k,Vec2(x+112*k,y+29*k),"Повторы предметов  "..dev.retries,colors.gold,{true,true})
        for i,event in ipairs(dev.history) do
            local str=string.format("%.1f  %s",now-event.at,event.text)
            local length=R.text_size and R.text_size(font,11*k,str).x or 0
            R.text(font,11*k*math.min(1,212*k/math.max(1,length)),Vec2(x+112*k,y+(30+i*17)*k),str,colors.white,{true,true})
        end
    end
    if not show and not (live and m.hud()) and not session.lock then
        if m.zones() then Combat.drawZones(k,screen,occupied) end
        return
    end
    local function rect(x,y,w,h,tint,r)
        if w>0 then R.filled_rect(Vec2(x,y),Vec2(x+w*k,y+h*k),tint,r*k) end
    end
    local function text(x,y,str,col,size,f)
        R.text(f or font,size*k,Vec2(math.floor(x),math.floor(y)),str,col,{true,true})
    end
    if not panel.widths or panel.scale~=worldScale or panel.hudSize~=hudScale or panel.measure~=R.text_size or panel.widthCount>=256 then
        panel.widths,panel.widthCount,panel.scale,panel.hudSize,panel.measure={},0,worldScale,hudScale,R.text_size
    end
    local function width(s,size)
        local key=k==worldScale and size or -size
        local widths=panel.widths[key]
        if not widths then widths={} panel.widths[key]=widths end
        if widths[s] then return widths[s] end
        panel.widthCount=panel.widthCount+1
        widths[s]=R.text_size and R.text_size(font,size*k,s).x/k or math.max(1,select(2,s:gsub("[^\128-\191]",""))*size*0.59)
        return widths[s]
    end
    local function card(x,y,w,h)
        Engine.hud.lens(x,y,w*k,h*k,10.5*k,k,false)
    end
    local function image(name,x,y,w,h,dim,radius)
        R.image(name,Vec2(x,y),Vec2(w*k,h*k),false,dim and colors.dim or colors.white,(radius or 5)*k)
    end
    local function lifeBar(x,y,w,progress,tint,urgent)
        rect(x,y,w,2,colors.slot,1)
        if progress<=0 then return end
        local length=w*k*progress
        local left=urgent and colors.gold or colors.mint
        Combat.gradient(x,y,length,2*k,left,tint,k)
        if length>4*k then rect(x+length-2*k,y,2,2,colors.white,1) end
    end
    local history=session.ribbon
    if history and not m.ribbon() then session.ribbon=nil
    elseif history and show then
        k=hudScale
        while history[1] and (now-history[1].at>=5 or now<history[1].at) do table.remove(history,1) end
        local total,hh=#history,36
        local top=py+math.min(0,extra or 0)*k
        local bottom=py+(hPanel+(extra and extra>0 and (sz.gap+sz.other) or 0))*k
        local y=bottom+sz.gap*k
        if y+hh*k>screen.y-3 then y=top-(hh+sz.gap)*k end
        if total>0 and y>=3 then
            local w=total*64+4
            local x=px+(sz.w-w)*0.5*k
            occupy(x,y,w,hh)
            card(x,y,w,hh)
            for i,v in ipairs(history) do
                local dx=x+(7+64*(i-1))*k
                local tint=v.double and colors.mint or colors.blue
                local age=math.max(0,now-v.at)
                image(texture(v.id),dx,y+7*k,22,22,false,6)
                text(dx+39*k,y+11*k,v.double and "Клон" or "Герой",tint,10)
                text(dx+39*k,y+24*k,string.format("%.1fс",age),colors.white,11)
                if i<total then rect(dx+58*k,y+9*k,1,18,colors.slot,0) end
            end
        end
    end
    k=worldScale
    local lockCard
    if session.lock and safeTarget(session.lock.u) then
        local u=session.lock.u
        local p,visible=(pos(u)+Vector(0,0,N.GetHealthBarOffset(u))):ToScreen()
        if p and visible then
            local tint=reflect(u) and colors.red or colors.mint
            local title=session.lock.solo and "ФОКУС • КЛОН" or "ФОКУС"
            if m.selection()==6 then title=session.lock.solo and "ФИКС • КЛОН" or "ФИКС" end
            local w=math.max(76,width(title,12)+32)
            lockCard={title=title,tint=tint,w=w,cx=p.x,y=p.y-94*k}
        end
    end
    local mode=live and (modes[clone.mode] or modes.manual) or waiting
    if live and session.escape and not session.escape.free then mode=modes.escort
    elseif live and clone.mode=="escort" then
        if clone.target then mode=modes.battle elseif clone.camp then mode=modes.forest end
    end
    local action=clone.action or "Готов"
    local wait,delay=Combat.returnTime(clone,Data.curtime or now)
    if live and wait and wait>0 and action=="Вручную" then
        local seconds=wait<=1 and string.format("%.1f",math.max(1,math.ceil(wait*10-0.000001))/10) or math.ceil(wait)
        action="Возврат "..seconds.."с"
    else wait=nil end
    local accent=mode[3]
    if action=="Лес" or action=="Разведка" then accent=colors.purple end
    if action=="Нет пути" or action=="Ошибка" or action=="Контроль" then accent=colors.red end
    local ttl=live and clone.ttl or 0
    if ttl>0 and clone.expiry then
        local left=clone.expiry-Combat.clock(Data.curtime)
        if left>0 and left<=ttl then ttl=left end
    end
    local remaining=ttl>0 and ((clone.estimated and "≈" or "")..(ttl<=3 and string.format("%.1f",math.ceil(ttl*10-0.000001)/10) or math.ceil(ttl)).."с") or nil
    local timeColor=ttl>0 and ttl<=3 and colors.red or accent
    local ratio=math.max(0,math.min(1,ttl/math.max(1,clone.life or 1)))
    if not live then action,remaining,ratio,timeColor=Engine.hud.summonStatus() end
    if remaining=="–" then remaining=nil end
    local targetName,distance,portrait
    if target then
        local id=N.GetUnitName(target) or ""
        if clone.id~=id then
            local name=GameLocalizer and GameLocalizer.FindNPC and GameLocalizer.FindNPC(id)
            clone.id=id
            clone.name=name and name~="" and name~=id and name or id:gsub("^npc_dota_hero_",""):gsub("_"," ")
            local real=id:match("^npc_dota_hero_") and not id:find("dummy",1,true) and not id:find("target",1,true)
            clone.image=real and ("panorama/images/heroes/icons/"..id.."_png.vtex_c") or nil
        end
        targetName,portrait=clone.name,clone.image
        distance=tostring(math.floor(pos(clone.ref):Distance2D(pos(target))+0.5))
    end
    local overhead,clockWidth
    if live and m.hud() then
        local p,visible=(pos(clone.ref)+Vector(0,0,N.GetHealthBarOffset(clone.ref))):ToScreen()
        if visible and p then
            clockWidth=remaining and math.max(29,width(remaining,12)+9) or 0
            local w=math.max(108,math.min(234,42+clockWidth+width(action,14)))
            if targetName then w=math.max(w,150,math.min(234,79+width(targetName,13))) end
            local h=targetName and 54 or 29
            overhead=place(p.x,p.y-(m.offset()+h-6)*k,w,h)
        end
    end
    if lockCard then lockCard.box=place(lockCard.cx,lockCard.y,lockCard.w,21) end
    if m.zones() then Combat.drawZones(k,screen,occupied) end
    if lockCard then
        local x,y=lockCard.box.x,lockCard.box.y
        card(x,y,lockCard.w,21)
        text(x+13*k,y+10*k,"",lockCard.tint,12,icons)
        text(x+(lockCard.w/2+8)*k,y+10*k,lockCard.title,lockCard.tint,12)
    end
    if overhead then
        local x,y,w,h=overhead.x,overhead.y,overhead.w/k,overhead.h/k
        local theme=panel.theme
        Engine.hud.lens(x,y,w*k,h*k,13*k,k,false)
        local cy=y+13*k
        local icon=action=="Щит" and clone.giftIcon or art[action]
        if icon then image(texture(icon),x+5*k,cy-9*k,18,18,false,9)
        else text(x+15*k,cy,badges[action] or mode[2],accent,14,icons) end
        text(x+(w+20-clockWidth)*0.5*k,cy,action,colors.white,math.min(14,(w-34-clockWidth)*14/math.max(1,width(action,14))))
        if remaining then text(x+(w-4-clockWidth/2)*k,cy,remaining,timeColor,12) end
        if targetName then
            rect(x+5*k,y+25*k,w-10,21,theme.slot,10)
            if portrait then image(portrait,x+7*k,y+27*k,17,17)
            else text(x+16*k,y+35*k,"",colors.gold,13,icons) end
            text(x+(w/2-7)*k,y+34*k,targetName,colors.white,math.min(13,(w-75)*13/math.max(1,width(targetName,13))))
            text(x+(w-24)*k,y+35*k,distance,colors.dim,math.min(11,35*11/math.max(1,width(distance,11))))
            local health=math.max(0,math.min(1,hp(target)/100))
            rect(x+28*k,y+43*k,w-72,1.5,colors.ink,1)
            Combat.gradient(x+28*k,y+43*k,(w-72)*health*k,1.5*k,colors.red,health<=0.3 and colors.red or colors.gold,k)
        end
        if ttl>0 then lifeBar(x+7*k,y+(h-4)*k,w-14,ratio,ttl<=3 and colors.red or theme.accent,ttl<=3) end
    end
    if show then
        k=hudScale
        local x,y=px,py
        local theme=panel.theme
        local owner=live and clone.unit or hero
        local unit=live and clone.ref or hero.ref
        local slots=panel.slots
        local equipped=false
        if not m.spellPanel() then
            if panel.unit~=unit or panel.t~=now or panel.session~=session then
                panel.unit,panel.t,panel.session=unit,now,session
                local source=live and clone or main
                if source.slotTime==now and source.slotOwner==unit and source.slotItems then
                    for i=0,5 do slots[i]=source.slotItems[i] end
                else
                    for i=0,5 do slots[i]=slotItem(unit,i) end
                end
            end
            for i=0,5 do
                if validRef(slots[i]) then equipped=true else slots[i]=nil end
            end
        end
        local function box(dx,dy,w,h,c,r)
            rect(x+dx*k,y+dy*k,w,h,c,r)
        end
        local function caption(str,left,right,cy,size,tint,align)
            local length=math.max(1,width(str,size))
            local span=right-left
            local pad=math.max(0,span-length)/2
            local center=(left+right)/2+(align or 0)*pad
            text(x+center*k,y+cy*k,str,tint,size*math.min(1,span/length))
        end
        local row=hPanel-48
        Engine.hud.lens(x,y,sz.w*k,hPanel*k,21*k,k,true)
        local function wash(dx,dy,w,h,r,c1,c2,c3,c4,base)
            Engine.hud.wash(x+dx*k,y+dy*k,w*k,h*k,r*k,c1,c2,c3,c4,base)
        end
        local function pod(dx,dy,w,h,r,fill)
            box(dx,dy,w,h,fill,r)
            if panel.shine then
                wash(dx,dy,w,h,r,theme.shine,theme.fade,theme.fade,theme.chip,theme.fade)
                box(dx+1,dy+1,w-2,h-2,theme.tray,r-1)
            end
        end
        box(9,7,34,34,panel.active and colors.mint or hover and colors.blue or theme.rim,17)
        image(texture(D),x+10.5*k,y+8.5*k,31,31,false,15.5)
        if panel.shine then wash(11,8.5,30,18,9,theme.shine,theme.fade,theme.fade,theme.fade,theme.fade) end
        local label=action
        if clone.mode=="lane" then
            if action=="Телепорт" and clone.teleport and laneNames[clone.teleport.lane] then
                label=clone.teleport.relief and "Защита базы" or ("ТП • "..laneNames[clone.teleport.lane])
            elseif action=="Пуш" then label=laneNames[clone.track] or "По линии"
            elseif action=="Осада" and seen(clone.orders.target) then
                local u=clone.orders.target
                label=string.format("%s %d%%",structureNames[E.GetClassName(u)] or (u==session.ancient and "Трон" or "Осада"),math.ceil(hp(u)))
            end
        end
        local lastSeconds=live and ttl>0 and ttl<=3
        local health=live and math.max(0,math.min(100,hp(clone.ref))) or 0
        local count=live and next(session.images) and Engine.hud.count() or 0
        local state=mode[1]
        if live and targetName then
            state=clone.pushCount and ("1 × "..clone.pushCount) or clone.strategyName or clone.intent or state
        elseif live and clone.mode=="lane" and action=="Пуш" then state="ПУШ"
        elseif not live then state=equipped and "Предметы героя" or "Способности героя" end
        if live and state==label then state=mode[1] end
        if live and clone.pin and clone.mode=="lane" then state="Фикс · "..laneNames[clone.pin] end
        if live and count>0 then state=state.."  ·  M×"..count end
        local tpProgress
        if live and has(clone.ref,"modifier_teleporting") then
            local left=Combat.remaining(clone.ref,"modifier_teleporting")
            if left>0 and left<=15 then
                state=string.format("ТП  %.1fс",math.ceil(left*10-0.000001)/10)
                local start=clone.teleport and clone.teleport.channelAt
                if start then tpProgress=math.max(0,now-start)/math.max(0.01,left+now-start) end
            end
        elseif live and clone.mode=="lane" and action=="Волна" and not clone.pin and count==0 then
            local lane=clone.track or project(clone.pos).lane
            if laneNames[lane] then state="Пуш · "..laneNames[lane] end
        end
        local clockVisible=remaining and remaining~=""
        local maxLabel=live and 146 or clockVisible and 194 or 247
        caption(label,51,maxLabel,16,15,colors.white,-1)
        local mood=clone.incoming and colors.red or live and accent or theme.ice
        box(51,30,5,5,mood,2.5)
        caption(state,62,maxLabel,32,11,theme.glassText,-1)
        if live then
            local tint=health<=25 and colors.red or health<=50 and colors.gold or colors.mint
            caption(string.format("HP %d%%",math.ceil(health)),149,195,19,11.5,theme.glassText)
            box(151,29,42,3.5,theme.tray,2)
            Combat.gradient(x+151*k,y+29*k,42*k*health/100,3.5*k,tint,health>50 and theme.ice or tint,1.7*k)
        end
        if wait then
            box(51,40,141,2,theme.chip,1)
            Combat.gradient(x+51*k,y+40*k,141*k*wait/delay,2*k,theme.ice,colors.white,k)
        elseif tpProgress then
            box(49,40,142,2,theme.chip,1)
            Combat.gradient(x+49*k,y+40*k,142*k*tpProgress,2*k,colors.blue,theme.ice,k)
        end
        if clockVisible then
            pod(200,9,51,30,15,lastSeconds and theme.urgent or theme.clock)
            caption(remaining,204,247,24,17.5,lastSeconds and colors.red or live and colors.white or timeColor)
        end
        if targetName then
            pod(8,46,244,31,15.5,theme.slot)
            if portrait then image(portrait,x+12*k,y+50*k,23,23,false,11.5)
            else text(x+23*k,y+61*k,"",colors.gold,14,icons) end
            local status,tint,progress,second,hex,thorn=Engine.hud.control(target)
            local space=second and 82 or status and math.min(61,width(status,10)+9) or 0
            local name=targetName
            if width(name,10.5)>149-space then
                local word=name:match("^%S+") or name
                if width(word,10.5)<=149-space then name=word
                else
                    local part=""
                    for c in word:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
                        if width(part..c.."…",10.5)>149-space then break end
                        part=part..c
                    end
                    name=part.."…"
                end
            end
            caption(name,40,189-space,58.5,12.5,colors.white,-1)
            if second then
                local function timer(left,id,time,fraction,color)
                    local clock=string.format("%.1f",math.ceil(time*10-0.000001)/10)
                    image(texture(id),x+left*k,y+52*k,13,13,false,5)
                    caption(clock,left+14,left+36,58.5,11,time<=0.55 and colors.gold or color,1)
                    box(left,68,36,2.5,theme.chip,1.2)
                    box(left,68,36*fraction,2.5,color,1.2)
                end
                timer(112,"item_sheepstick",hex,progress,colors.mint)
                timer(153,THORN,thorn,second,colors.purple)
            elseif status then
                caption(status,190-space,190,58,11,tint,1)
                if progress then
                    box(193,68,48,2.5,theme.chip,1.25)
                    box(193,68,48*progress,2.5,tint,1.25)
                end
            end
            caption(distance.." ед.",193,243,progress and not second and 58 or 61,11,theme.glassText,1)
            local percent=math.max(0,math.min(1,hp(target)/100))
            local healthWidth=second and 66 or 149
            box(40,68,healthWidth,2.5,theme.chip,1.2)
            Combat.gradient(x+40*k,y+68*k,healthWidth*k*percent,2.5*k,colors.red,colors.gold,1.2*k)
        end
        box(19,hPanel-9,222,3,theme.tray,1.5)
        if remaining and ratio>0 then
            local span=222*ratio
            local start=lastSeconds and colors.red or colors.mint
            local finish=lastSeconds and colors.gold or theme.accent
            Combat.gradient(x+19*k,y+(hPanel-9)*k,span*k,3*k,start,finish,1.5*k)
            if span>6 then box(16+span,hPanel-9,3,3,colors.white,1.5) end
        end
        if extra then
            Engine.hud.lens(x,y+extra*k,sz.w*k,sz.other*k,17*k,k,false)
            box(20,extra+10,79,1,theme.chip,0.5)
            box(161,extra+10,79,1,theme.chip,0.5)
            caption("ГЕРОЙ",100,160,extra+10,10,theme.glassText)
        end
        local function tile(left,ab,id,index)
            local w=equipped and 36 or 33
            if extra then
                local other=Engine.hud.counterpart(id,equipped,index)
                local value,color=Engine.hud.state(other)
                box(left,extra+18,w,16,theme.tray,8)
                caption(value,left+1,left+w-1,extra+26,11,color)
            end
            if not id or id=="" then
                box(left,row,w,30,theme.empty,10)
                box(left+w/2-2,row+13,4,4,theme.chip,2)
                return
            end
            local actor=live and clone or main
            local pending=actor.pending and ab and actor.pending.ref==ab
            local follow=live and id==THORN and clone.follow and now<clone.follow.untilTime
            local flash=panel.glint and panel.shine and ab and ab==actor.lastCast and actor.lastCastAt and now-actor.lastCastAt<0.24
            local edge=follow and colors.gold or pending and colors.mint or flash and colors.white or theme.rim
            box(left-1,row-1,w+2,32,edge,10)
            local known=validRef(ab) and (equipped or not A.GetLevel or A.GetLevel(ab)>0)
            local cd=known and (A.GetCooldown(ab) or 0) or 0
            image(texture(id),x+left*k,y+row*k,w,30,not known or cd>0,9)
            if not known or cd>0 then box(left,row,w,30,colors.shade,9) end
            if not known then return end
            if flash then
                box(left,row,w,30,theme.flash,9)
            elseif panel.shine then
                wash(left+2,row,w-4,9,4.5,theme.sky,theme.fade,theme.fade,theme.fade,theme.fade)
            end
            local color,amount
            if cd>0 then
                local full=A.GetCooldownLength and A.GetCooldownLength(ab) or 0
                local last=cd<1 and m.finishCD()
                local clock=last and string.format("%.1f",math.ceil(cd*10-0.000001)/10) or tostring(math.ceil(cd))
                caption(clock,left+2,left+w-2,row+15,14.5,last and colors.mint or colors.white)
                color,amount=last and colors.mint or colors.gold,full>cd and 1-cd/full or 0
            else
                local low=(A.GetManaCost(ab) or 0)>((id==D and hero or owner).mana or 0)
                color,amount=low and colors.blue or colors.mint,1
                if A.CanBeExecuted(ab)~=-1 and not low then color=colors.dim end
            end
            box(left+5,row+32,w-10,2,theme.tray,1)
            box(left+5,row+32,(w-10)*amount,2,color,1)
        end
        if equipped then
            for i=0,5 do
                local ab=slots[i]
                tile(12+40*i,ab,ab and itemName(ab),i)
            end
        else
            for i,id in ipairs(spellRow) do
                local source=id==D and hero or owner
                tile(26.5+58*(i-1),source.ability_by_name and source.ability_by_name[id],id)
            end
        end
    end
end
local function register(name,fn)
    CallbacksManager:set(name,fn,SCRIPT_ID)
end
register("OnUpdate",Engine.update)
register("OnPreReload",function()
    if type(UI)=="table" and UI.__betterArcWarden==instance then UI.__betterArcWarden=nil end
    Engine.hud.savePanel()
end)
register("OnGameEnd",function()
    Engine.hud.savePanel()
    panel={slots={}}
    copy=Data.init_hero()
    reset()
    now=nil
end)
register("OnDraw",Engine.hud.draw)
register("OnKeyEvent",function(e)
    if Engine.hud.panelKey(e)==false then return false end
    return comboKey(e)
end)
register("OnModifierCreate",function(u,mod)
    if not session.enabled then return end
    local id=Modifier.GetName(mod)
    if session.checking then session.safe[u],session.visibility[u]=nil,nil end
    if session.heldRef==u then session.heldRef=nil end
    if session.barrierUnit==u then session.barrierUnit=nil end
    if session.windowUnit==u then session.windowUnit=nil end
    local state=session.defenses[u]
    if state then state.at,state.scan=nil,nil end
    if (main.pending and main.pending.effect==id or clone.pending and clone.pending.effect==id) and Modifier.GetCaster then
        local caster=Modifier.GetCaster(mod)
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
    elseif id==FIELD_THINKER then fieldCreated(u,mod)
    elseif id==SILENCE then Combat.markEvent(u,true)
    elseif id=="modifier_kill" and u==clone.ref and Data.inventory_update then Data.inventory_update(u) end
end)
register("OnModifierDestroy",function(u,mod)
    if not session.enabled then return end
    local id=Modifier.GetName(mod)
    if session.checking then session.safe[u],session.visibility[u]=nil,nil end
    if session.heldRef==u then session.heldRef=nil end
    if session.barrierUnit==u then session.barrierUnit=nil end
    if session.windowUnit==u then session.windowUnit=nil end
    if session.defenses[u] then session.defenses[u].at=nil end
    if id==SILENCE then Combat.markEvent(u,false)
    elseif id=="modifier_arc_warden_spark_wraith_thinker" then
        local z=session.sparks[u]
        if z and (mod==z.mod or not validRef(u) or not N.GetModifier or N.GetModifier(u,id)~=z.mod) then
            session.sparks[u],session.orderedSparks=nil,nil
        end
    elseif id==FIELD_THINKER then
        for i=#session.fields,1,-1 do
            local z=session.fields[i]
            if z.thinker==u and (mod==z.mod or not validRef(u) or not N.GetModifier or N.GetModifier(u,id)~=z.mod) then
                table.remove(session.fields,i)
            end
        end
    end
end)
register("OnEntityHurt",function(e)
    if not session.enabled or type(e)~="table" or not e.source or not e.target then return end
    if e.target==clone.ref and (not e.damage or e.damage>0) then Combat.hitBy(e.source) end
    if e.ability then return end
    for i,shot in ipairs(session.shots) do
        if shot.source==e.source and shot.target==e.target and shot.land<=Data.curtime+0.2 then
            table.remove(session.shots,i)
            break
        end
    end
    local hits=session.hits[e.target]
    if not hits then return end
    local pick
    for i,h in ipairs(hits) do
        if h.source==e.source and h.land<=Data.curtime+0.2 and (not pick or h.land<hits[pick].land) then pick=i end
    end
    if pick then
        table.remove(hits,pick)
        if e.source==clone.ref and clone.shot==e.target then clone.lethalUntil=nil end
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
            and E.GetHealth(p.target)<=damage(clone,p.target) then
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
    if not single and Player.GetSelectedUnits and (not e.npc or selected or original or next(session.images) or next(session.casts)) then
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
    if original and not session.saving then
        main.orders,main.stopWhenIdle,main.helpOrder={},nil,nil
    end
    if original and main.mode=="battle" and not session.saving then
        session.handoff=nil
        if not selected and not session.lock and m.selection()<=4 and m.adaptive() and m.passCombo()
            and m.help() and clone.joined and alive(clone.ref) and main.target and main.target==clone.target then
            session.handoff={owner=clone.ref,u=clone.target,selection=m.selection()}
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
        end
        if not selected or not alive(clone.ref) then return end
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
    pcall(function() UI.__betterArcWarden=instance end)
end

report("loaded / better_arc_warden_uc")
return {}
