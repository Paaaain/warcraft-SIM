---@meta kkprenative.j

---@class jass.japi
local mt = {}
---@return integer
function mt.DzGetBuffBar() end

---@param row integer
---@param col integer
---@return integer
function mt.DzGetBuffBarButton(row, col) end

---@param row integer
---@param col integer
function mt.DzBuffBarResize(row, col) end

---@param flag boolean
function mt.DzSetBuffBarShowDuplicatedBuff(flag) end

---@param target   unit
---@param source   unit
---@param typeId   integer
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@param data4    real
---@param data5    real
---@param data6    real
---@param data7    real
---@param data8    real
---@param data9    real
---@param data10   real
---@param data11   real
---@return boolean
function mt.DzUnitAddBuff(target, source, typeId, buffId, level, priority, duration, data1, data2, data3, data4, data5, data6, data7, data8, data9, data10, data11) end

---@param target       unit
---@param buffId       integer
---@param level        integer
---@param priority     integer
---@param duration     real
---@param detectPlayer player
---@param detectType   integer
---@return boolean
function mt.DzUnitAddBuffBdet(target, buffId, level, priority, duration, detectPlayer, detectType) end

---@param target       unit
---@param buffId       integer
---@param level        integer
---@param priority     integer
---@param duration     real
---@param invulnerable integer
---@return boolean
function mt.DzUnitAddBuffBUan(target, buffId, level, priority, duration, invulnerable) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBFig(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBEfn(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBhwd(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBplg(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBrai(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBHwe(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBTLF(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param armor    real
---@return boolean
function mt.DzUnitAddBuffBdef(target, buffId, level, priority, duration, armor) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param dps      real
---@return boolean
function mt.DzUnitAddBuffBdig(target, source, buffId, level, priority, duration, dps) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBHds(target, buffId, level, priority, duration) end

---@param target       unit
---@param source       unit
---@param buffId       integer
---@param level        integer
---@param priority     integer
---@param duration     real
---@param dps          real
---@param owner        player
---@param unitId       integer
---@param count        integer
---@param lifeTime     real
---@param summonBuffId integer
---@return boolean
function mt.DzUnitAddBuffBNdo(target, source, buffId, level, priority, duration, dps, owner, unitId, count, lifeTime, summonBuffId) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBNdi(target, buffId, level, priority, duration) end

---@param target      unit
---@param source      unit
---@param buffId      integer
---@param level       integer
---@param priority    integer
---@param duration    real
---@param moveSpeed   real
---@param attackSpeed real
---@param disableType integer
---@param missChance  real
---@return boolean
function mt.DzUnitAddBuffBNdh(target, source, buffId, level, priority, duration, moveSpeed, attackSpeed, disableType, missChance) end

---@param target      unit
---@param source      unit
---@param buffId      integer
---@param level       integer
---@param priority    integer
---@param duration    real
---@param moveSpeed   real
---@param attackSpeed real
---@return boolean
function mt.DzUnitAddBuffBOeq(target, source, buffId, level, priority, duration, moveSpeed, attackSpeed) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param health   real
---@param mana     real
---@return boolean
function mt.DzUnitAddBuffBeat(target, buffId, level, priority, duration, health, mana) end

---@param target        unit
---@param buffId        integer
---@param level         integer
---@param priority      integer
---@param duration      real
---@param attackCount   integer
---@param disableWeapon integer
---@param enableWeapon  integer
---@param treeId        integer
---@return boolean
function mt.DzUnitAddBuffBgra(target, buffId, level, priority, duration, attackCount, disableWeapon, enableWeapon, treeId) end

---@param target     unit
---@param source     unit
---@param buffId     integer
---@param level      integer
---@param priority   integer
---@param duration   real
---@param owner      player
---@param fallTime   real
---@param height     real
---@param meleeRange real
---@return boolean
function mt.DzUnitAddBuffBena(target, source, buffId, level, priority, duration, owner, fallTime, height, meleeRange) end

---@param target     unit
---@param source     unit
---@param buffId     integer
---@param level      integer
---@param priority   integer
---@param duration   real
---@param owner      player
---@param fallTime   real
---@param height     real
---@param meleeRange real
---@return boolean
function mt.DzUnitAddBuffBeng(target, source, buffId, level, priority, duration, owner, fallTime, height, meleeRange) end

---@param target     unit
---@param source     unit
---@param buffId     integer
---@param level      integer
---@param priority   integer
---@param duration   real
---@param owner      player
---@param fallTime   real
---@param height     real
---@param meleeRange real
---@return boolean
function mt.DzUnitAddBuffBwea(target, source, buffId, level, priority, duration, owner, fallTime, height, meleeRange) end

---@param target     unit
---@param source     unit
---@param buffId     integer
---@param level      integer
---@param priority   integer
---@param duration   real
---@param owner      player
---@param fallTime   real
---@param height     real
---@param meleeRange real
---@return boolean
function mt.DzUnitAddBuffBweb(target, source, buffId, level, priority, duration, owner, fallTime, height, meleeRange) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param dps      real
---@return boolean
function mt.DzUnitAddBuffBEer(target, source, buffId, level, priority, duration, dps) end

---@param target     unit
---@param source     unit
---@param buffId     integer
---@param level      integer
---@param priority   integer
---@param duration   real
---@param missChance real
---@return boolean
function mt.DzUnitAddBuffBcrsV2(target, source, buffId, level, priority, duration, missChance) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBeye(target, buffId, level, priority, duration) end

---@param target      unit
---@param buffId      integer
---@param level       integer
---@param priority    integer
---@param duration    real
---@param owner       player
---@param armorReduce real
---@return boolean
function mt.DzUnitAddBuffBfae(target, buffId, level, priority, duration, owner, armorReduce) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param owner    player
---@return boolean
function mt.DzUnitAddBuffBshs(target, buffId, level, priority, duration, owner) end

---@param target         unit
---@param buffId         integer
---@param level          integer
---@param priority       integer
---@param duration       real
---@param splitCount     integer
---@param splitDelay     real
---@param attackNeeded   integer
---@param healthBonus    real
---@param lifeTimeBonus  real
---@param maxCount       integer
---@param remainingCount integer
---@param distance       real
---@return boolean
function mt.DzUnitAddBuffBNlm(target, buffId, level, priority, duration, splitCount, splitDelay, attackNeeded, healthBonus, lifeTimeBonus, maxCount, remainingCount, distance) end

---@param target            unit
---@param source            unit
---@param buffId            integer
---@param level             integer
---@param priority          integer
---@param duration          real
---@param damage            real
---@param interval          real
---@param moveSpeedReduce   real
---@param attackSpeedReduce real
---@param attackReduce      real
---@return boolean
function mt.DzUnitAddBuffBNso(target, source, buffId, level, priority, duration, damage, interval, moveSpeedReduce, attackSpeedReduce, attackReduce) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBPSE(target, source, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param damage   real
---@return boolean
function mt.DzUnitAddBuffBHfa(target, buffId, level, priority, duration, damage) end

---@param target         unit
---@param buffId         integer
---@param level          integer
---@param priority       integer
---@param duration       real
---@param debuffDuration real
---@param armor          real
---@return boolean
function mt.DzUnitAddBuffBUfa(target, buffId, level, priority, duration, debuffDuration, armor) end

---@param target      unit
---@param source      unit
---@param buffId      integer
---@param level       integer
---@param priority    integer
---@param duration    real
---@param moveSpeed   real
---@param attackSpeed real
---@return boolean
function mt.DzUnitAddBuffBfro(target, source, buffId, level, priority, duration, moveSpeed, attackSpeed) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param unitId   integer
---@return boolean
function mt.DzUnitAddBuffBOhx(target, source, buffId, level, priority, duration, unitId) end

---@param target         unit
---@param buffId         integer
---@param level          integer
---@param priority       integer
---@param duration       real
---@param damageIncrease real
---@param armor          real
---@param healthRegen    real
---@param manaRegen      real
---@return boolean
function mt.DzUnitAddBuffBNht(target, buffId, level, priority, duration, damageIncrease, armor, healthRegen, manaRegen) end

---@param target                 unit
---@param source                 unit
---@param buffId                 integer
---@param level                  integer
---@param priority               integer
---@param duration               real
---@param moveSpeedUpdateCount   real
---@param attackSpeedUpdateCount real
---@param pauseDuration          real
---@param heroPauseDuration      real
---@return boolean
function mt.DzUnitAddBuffBprg(target, source, buffId, level, priority, duration, moveSpeedUpdateCount, attackSpeedUpdateCount, pauseDuration, heroPauseDuration) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBhea(target, source, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param health   real
---@param mana     real
---@return boolean
function mt.DzUnitAddBuffBrej(target, buffId, level, priority, duration, health, mana) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param mana     real
---@param dispel   integer
---@return boolean
function mt.DzUnitAddBuffBIrm(target, buffId, level, priority, duration, mana, dispel) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param health   real
---@param dispel   integer
---@return boolean
function mt.DzUnitAddBuffBIrl(target, buffId, level, priority, duration, health, dispel) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param health   real
---@param mana     real
---@param dispel   integer
---@return boolean
function mt.DzUnitAddBuffBIrg(target, buffId, level, priority, duration, health, mana, dispel) end

---@param target      unit
---@param source      unit
---@param buffId      integer
---@param level       integer
---@param priority    integer
---@param duration    real
---@param mirrorImage integer
---@return boolean
function mt.DzUnitAddBuffBfre(target, source, buffId, level, priority, duration, mirrorImage) end

---@param target      unit
---@param buffId      integer
---@param level       integer
---@param priority    integer
---@param duration    real
---@param armorReduce real
---@return boolean
function mt.DzUnitAddBuffBIcb(target, buffId, level, priority, duration, armorReduce) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBIrb(target, buffId, level, priority, duration) end

---@param target      unit
---@param buffId      integer
---@param level       integer
---@param priority    integer
---@param duration    real
---@param lifeSteal   real
---@param damageBonus real
---@return boolean
function mt.DzUnitAddBuffBIpv(target, buffId, level, priority, duration, lifeSteal, damageBonus) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBUcb(target, source, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param damage   real
---@return boolean
function mt.DzUnitAddBuffBEia(target, buffId, level, priority, duration, damage) end

---@param target      unit
---@param buffId      integer
---@param level       integer
---@param priority    integer
---@param duration    real
---@param manaCost    real
---@param interval    real
---@param area        real
---@param damage      real
---@param targetFlags integer
---@param owner       player
---@return boolean
function mt.DzUnitAddBuffBEim(target, buffId, level, priority, duration, manaCost, interval, area, damage, targetFlags, owner) end

---@param target      unit
---@param buffId      integer
---@param level       integer
---@param priority    integer
---@param duration    real
---@param manaCost    real
---@param interval    real
---@param area        real
---@param damage      real
---@param targetFlags integer
---@param owner       player
---@return boolean
function mt.DzUnitAddBuffBNpi(target, buffId, level, priority, duration, manaCost, interval, area, damage, targetFlags, owner) end

---@param target      unit
---@param buffId      integer
---@param level       integer
---@param priority    integer
---@param duration    real
---@param manaCost    real
---@param interval    real
---@param area        real
---@param damage      real
---@param targetFlags integer
---@param owner       player
---@return boolean
function mt.DzUnitAddBuffBpig(target, buffId, level, priority, duration, manaCost, interval, area, damage, targetFlags, owner) end

---@param target      unit
---@param buffId      integer
---@param level       integer
---@param priority    integer
---@param duration    real
---@param manaCost    real
---@param interval    real
---@param area        real
---@param damage      real
---@param targetFlags integer
---@param owner       player
---@return boolean
function mt.DzUnitAddBuffBIcf(target, buffId, level, priority, duration, manaCost, interval, area, damage, targetFlags, owner) end

---@param maxSize integer
---@return boolean
function mt.DzStartManageInventory(maxSize) end

---@param slot   integer
---@param hotkey string
---@return boolean
function mt.DzSetInventoryHotkey(slot, hotkey) end

---@return integer
function mt.DzGetInventoryMaxSize() end

---@param slot integer
---@return integer
function mt.DzGetInventoryDropSlotOrderID(slot) end

---@param slot integer
---@return integer
function mt.DzGetInventoryUseSlotOrderID(slot) end

---@param slot integer
---@return integer
function mt.DzGetInventoryBarButton(slot) end

---@param whichTrigger trigger
---@param whichPlayer  player
---@return event
function mt.DzTriggerRegisterPlayerUnitSwapItemSlotEvent(whichTrigger, whichPlayer) end

---@return integer
function mt.DzGetSwapItemSlotEventFromSlotID() end

---@return integer
function mt.DzGetSwapItemSlotEventToSlotID() end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@return boolean
function mt.DzUnitAddBuffBUim(target, source, buffId, level, priority, duration, data1, data2) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@return boolean
function mt.DzUnitAddBuffBNin(target, source, buffId, level, priority, duration, data1, data2) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@param data4    real
---@return boolean
function mt.DzUnitAddBuffBinf(target, buffId, level, priority, duration, data1, data2, data3, data4) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@return boolean
function mt.DzUnitAddBuffBinv(target, buffId, level, priority, duration, data1) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBvul(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@return boolean
function mt.DzUnitAddBuffBlsh(target, buffId, level, priority, duration, data1, data2, data3) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@param data4    integer
---@param owner    player
---@return boolean
function mt.DzUnitAddBuffBlshV2(target, buffId, level, priority, duration, data1, data2, data3, data4, owner) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBams(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@return boolean
function mt.DzUnitAddBuffBam2(target, buffId, level, priority, duration, data1) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@param data4    real
---@param data5    real
---@param data6    real
---@param data7    real
---@param data8    integer
---@param data9    integer
---@param data10   integer
---@return boolean
function mt.DzUnitAddBuffBmfl(target, buffId, level, priority, duration, data1, data2, data3, data4, data5, data6, data7, data8, data9, data10) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@return boolean
function mt.DzUnitAddBuffBNms(target, buffId, level, priority, duration, data1, data2) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@return boolean
function mt.DzUnitAddBuffBOmi(target, source, buffId, level, priority, duration, data1, data2) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@return boolean
function mt.DzUnitAddBuffBIil(target, source, buffId, level, priority, duration, data1, data2) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@param data4    integer
---@param data5    integer
---@param data6    integer
---@param data7    real
---@param owner    player
---@param data8    integer
---@return boolean
function mt.DzUnitAddBuffBNpa(target, buffId, level, priority, duration, data1, data2, data3, data4, data5, data6, data7, owner, data8) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBNpm(target, buffId, level, priority, duration) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBpsh(target, source, buffId, level, priority, duration) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    integer
---@return boolean
function mt.DzUnitAddBuffBply(target, source, buffId, level, priority, duration, data1) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@return boolean
function mt.DzUnitAddBuffBNsa(target, buffId, level, priority, duration, data1, data2, data3) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@return boolean
function mt.DzUnitAddBuffBHtc(target, source, buffId, level, priority, duration, data1, data2) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@return boolean
function mt.DzUnitAddBuffBCtc(target, source, buffId, level, priority, duration, data1, data2) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    integer
---@param data3    real
---@param data4    integer
---@param data5    real
---@param data6    real
---@return boolean
function mt.DzUnitAddBuffBNfy(target, buffId, level, priority, duration, data1, data2, data3, data4, data5, data6) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@return boolean
function mt.DzUnitAddBuffBNcg(target, source, buffId, level, priority, duration, data1, data2, data3) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBNto(target, buffId, level, priority, duration) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@return boolean
function mt.DzUnitAddBuffBuhf(target, source, buffId, level, priority, duration, data1, data2) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@return boolean
function mt.DzUnitAddBuffBuns(target, source, buffId, level, priority, duration, data1, data2) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBOvc(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBOvd(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBOwd(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@return boolean
function mt.DzUnitAddBuffBImo(target, buffId, level, priority, duration, data1, data2, data3) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBNwm(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBmec(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBNsg(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBNsq(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBNsw(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@param data4    integer
---@return boolean
function mt.DzUnitAddBuffBOwk(target, buffId, level, priority, duration, data1, data2, data3, data4) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBfrz(target, source, buffId, level, priority, duration) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@param data4    integer
---@return boolean
function mt.DzUnitAddBuffBliq(target, source, buffId, level, priority, duration, data1, data2, data3, data4) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@param data4    real
---@param data5    real
---@return boolean
function mt.DzUnitAddBuffBNab(target, source, buffId, level, priority, duration, data1, data2, data3, data4, data5) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBNsl(target, source, buffId, level, priority, duration) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@return boolean
function mt.DzUnitAddBuffBHbn(target, source, buffId, level, priority, duration, data1, data2) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@return boolean
function mt.DzUnitAddBuffBbsk(target, source, buffId, level, priority, duration, data1, data2, data3) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBNdm(target, buffId, level, priority, duration) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param owner    player
---@param data1    integer
---@param data2    integer
---@param data3    real
---@param data4    integer
---@return boolean
function mt.DzUnitAddBuffBNba(target, source, buffId, level, priority, duration, owner, data1, data2, data3, data4) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@return boolean
function mt.DzUnitAddBuffBNrd(target, source, buffId, level, priority, duration, data1) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@return boolean
function mt.DzUnitAddBuffBblo(target, source, buffId, level, priority, duration, data1, data2, data3) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    real
---@return boolean
function mt.DzUnitAddBuffBfzy(target, source, buffId, level, priority, duration, data1, data2, data3) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@return boolean
function mt.DzUnitAddBuffBNbf(target, source, buffId, level, priority, duration, data1) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@return boolean
function mt.DzUnitAddBuffBCbf(target, source, buffId, level, priority, duration, data1) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    integer
---@param data2    integer
---@return boolean
function mt.DzUnitAddBuffBpos(target, source, buffId, level, priority, duration, data1, data2) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBpoc(target, buffId, level, priority, duration) end

---@param target   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@return boolean
function mt.DzUnitAddBuffBcmg(target, buffId, level, priority, duration) end

---@param target   unit
---@param source   unit
---@param buffId   integer
---@param level    integer
---@param priority integer
---@param duration real
---@param data1    real
---@param data2    real
---@param data3    integer
---@param data4    real
---@return boolean
function mt.DzUnitAddBuffBclf(target, source, buffId, level, priority, duration, data1, data2, data3, data4) end

---@param Unit      unit
---@param abil_code integer
---@param value     real
---@return boolean
function mt.DzSetUnitAbilityDataF(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityDataF(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     real
---@return boolean
function mt.DzSetUnitAbilityDataG(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityDataG(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     real
---@return boolean
function mt.DzSetUnitAbilityDataH(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityDataH(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     real
---@return boolean
function mt.DzSetUnitAbilityDataI(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityDataI(Unit, abil_code) end

return mt
