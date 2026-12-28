pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Plugins
import qs.services
import deeadly137.desktoppet

// Entry-point-owned world coordinator holding live pet, treat, and particle state, AI/social
// orchestration, IPC actions, and right-click menu state. Published through `Hooks` so disabling
// or hot-reloading the plugin tears down the simulation and stops FrameAnimation cleanly.
Scope {
    id: root

    required property SettingsObject settings

    readonly property string owner: "deeadly137/desktoppet"
    readonly property int countSetting: Math.max(1, settings?.count ?? 1)
    readonly property real scaleSetting: settings?.scale ?? 1
    readonly property bool sharedMonitors: settings?.sharedMonitors ?? false
    readonly property bool interactionsEnabled: settings?.interactions ?? true

    readonly property real artScale: Math.max(0.25, Math.min(4, scaleSetting))
    readonly property real petSize: catalog.baseSize * artScale

    readonly property PetCatalog catalog: PetCatalog {}
    readonly property ScreenTopology topology: ScreenTopology {}
    readonly property PetPhysics physics: PetPhysics {
        catalog: root.catalog
        topology: root.topology
    }

    // Live simulation entities. Treats and particles live in ListModels so spawning/expiring
    // never rebuilds sibling delegates across screens.
    property list<PetAgent> pets: []
    readonly property alias treats: treatsModel
    readonly property alias particles: particlesModel

    // Active right-click menu state (at most one open across all screens).
    property int menuPetId: -1
    property string menuScreen: ""
    property real menuX: 0
    property real menuY: 0

    property bool unloaded: false
    property int _nextPetId: 1
    property int _nextTreatId: 1
    property int _nextParticleId: 1

    function scopeFor(pet: PetAgent): var {
        return topology.scopeFor(sharedMonitors, pet ? pet.homeScreen : "");
    }

    function screenOf(pet: PetAgent, scope: var): var {
        return topology.screenAt(pet.x + petSize / 2, pet.y + petSize / 2, scope);
    }

    function reachableFor(pet: PetAgent): var {
        const scope = scopeFor(pet);
        const cur = screenOf(pet, scope);
        if (!cur)
            return [];
        return sharedMonitors ? topology.horizontallyReachable(cur, scope) : [cur];
    }

    function petById(id: int): PetAgent {
        for (let i = 0; i < pets.length; i++) {
            if (pets[i].petId === id)
                return pets[i];
        }
        return null;
    }

    function treatById(id: int): var {
        for (let i = 0; i < treatsModel.count; i++) {
            const t = treatsModel.get(i);
            if (t.treatId === id)
                return t;
        }
        return null;
    }

    function destroyAll(items: var): void {
        for (let i = 0; i < items.length; i++)
            items[i].destroy();
    }

    function clearEntities(): void {
        closeMenu();
        const existing = [];
        for (let i = 0; i < pets.length; i++)
            existing.push(pets[i]);
        pets = [];
        destroyAll(existing);
        treatsModel.clear();
        particlesModel.clear();
    }

    function shutdown(): void {
        if (unloaded)
            return;
        unloaded = true;
        clearEntities();
        topology.clear();
    }

    // `root` is already gone when the loader calls this; `Component.onDestruction` did the cleanup
    function onUnload(): void {
        Hooks.unregister("deeadly137/desktoppet");
    }

    function syncPets(): void {
        if (unloaded)
            return;

        const screens = topology.screens;
        if (screens.length === 0) {
            clearEntities();
            return;
        }

        const targetPerScope = Math.max(1, Math.min(8, countSetting));
        const toDestroy = [];

        if (sharedMonitors) {
            const next = [];
            for (let i = 0; i < pets.length; i++) {
                const p = pets[i];
                if (next.length < targetPerScope) {
                    p.homeScreen = "";
                    next.push(p);
                } else {
                    if (menuPetId === p.petId)
                        closeMenu();
                    toDestroy.push(p);
                }
            }
            while (next.length < targetPerScope) {
                const agent = petAgentComp.createObject(root, {
                    petId: _nextPetId++,
                    homeScreen: ""
                });
                placePet(agent, screens[next.length % screens.length]);
                next.push(agent);
            }
            pets = next;
        } else {
            const buckets = {};
            for (const s of screens)
                buckets[s.name] = [];

            const extras = [];
            for (let i = 0; i < pets.length; i++) {
                const p = pets[i];
                if (p.homeScreen !== "" && buckets[p.homeScreen] && buckets[p.homeScreen].length < targetPerScope)
                    buckets[p.homeScreen].push(p);
                else
                    extras.push(p);
            }

            const next = [];
            for (const s of screens) {
                const bucket = buckets[s.name];
                while (bucket.length < targetPerScope) {
                    const agent = extras.length > 0 ? extras.pop() : petAgentComp.createObject(root, {
                        petId: _nextPetId++
                    });
                    agent.homeScreen = s.name;
                    agent.placed = false;
                    placePet(agent, s);
                    bucket.push(agent);
                }
                for (const p of bucket)
                    next.push(p);
            }

            for (const leftover of extras) {
                if (menuPetId === leftover.petId)
                    closeMenu();
                toDestroy.push(leftover);
            }
            pets = next;
        }

        destroyAll(toDestroy);

        for (let i = 0; i < pets.length; i++) {
            const p = pets[i];
            if (!p.placed) {
                const scope = scopeFor(p);
                if (scope.length > 0)
                    placePet(p, scope[i % scope.length]);
            }
        }
    }

    function placePet(pet: PetAgent, scr: var): void {
        if (!pet || !scr || scr.width <= 0 || scr.height <= 0)
            return;

        const lo = topology.minX(scr) + 50;
        const hi = topology.maxX(scr, petSize) - 50;
        pet.clearActivity();
        pet.x = hi > lo ? lo + Math.random() * (hi - lo) : (topology.minX(scr) + topology.maxX(scr, petSize)) / 2;
        pet.y = topology.floorY(scr, petSize);
        pet.vx = 0;
        pet.vy = 0;
        pet.onGround = true;
        pet.placed = true;
        pet.setAnim(catalog.pickIdleAnim());
        pet.nextDecisionAt = Date.now() + 1800 + Math.random() * 2800;
    }

    function walkTo(pet: PetAgent, targetX: real): void {
        pet.climbing = false;
        pet.ceilingWalk = false;
        pet.walkTarget = targetX;
        pet.walkTargetActive = true;
        pet.facingRight = targetX > pet.x;
        pet.setAnim("walk");
    }

    function walkRandom(pet: PetAgent): void {
        const reachable = reachableFor(pet);
        if (reachable.length === 0)
            return;

        const cur = reachable[0];
        let dest = cur;
        if (reachable.length > 1 && Math.random() < 0.45) {
            const others = reachable.slice(1);
            dest = others[Math.floor(Math.random() * others.length)];
        }

        const margin = Math.min(100, Math.max(16, (dest.width - petSize) * 0.15));
        const lo = topology.minX(dest) + margin;
        const hi = topology.maxX(dest, petSize) - margin;
        const targetX = hi > lo ? lo + Math.random() * (hi - lo) : (topology.minX(dest) + topology.maxX(dest, petSize)) / 2;
        walkTo(pet, targetX);
    }

    function startClimb(pet: PetAgent): void {
        const walls = topology.outerWalls(reachableFor(pet), petSize);
        if (walls.length === 0)
            return;

        let chosen = walls[0];
        let bestDist = Math.abs(chosen.x - pet.x);
        for (let i = 1; i < walls.length; i++) {
            const d = Math.abs(walls[i].x - pet.x);
            if (d < bestDist) {
                bestDist = d;
                chosen = walls[i];
            }
        }

        pet.clearActivity();
        pet.climbDir = chosen.dir;
        pet.facingRight = chosen.dir > 0;
        pet.climbing = true;
        pet.walkTarget = chosen.x;
        pet.walkTargetActive = true;
        pet.setAnim("walk");
    }

    function hopPet(pet: PetAgent, vxOverride: real): void {
        if (!pet)
            return;
        pet.clearActivity();
        pet.onGround = false;
        pet.vy = -5.5 - Math.random() * 2;
        pet.vx = isNaN(vxOverride) ? (Math.random() - 0.5) * 4.5 : vxOverride;
        if (Math.abs(pet.vx) > 0.3)
            pet.facingRight = pet.vx > 0;
        pet.setAnim("jump");
    }

    function sitPet(pet: PetAgent): void {
        if (!pet)
            return;
        pet.clearActivity();
        pet.vx = 0;
        pet.setAnim(Math.random() < 0.5 ? "sit" : "flat");
        pet.nextDecisionAt = Date.now() + 7000 + Math.random() * 4000;
        spawnParticle("bedtime", "secondary", pet.x + petSize * 0.5, pet.y + petSize * 0.2);
    }

    function movePetToScreen(pet: PetAgent, dest: var, targetX: real): void {
        if (!pet || !dest)
            return;

        const canWalk = reachableFor(pet).some(s => s.name === dest.name);
        pet.clearActivity();
        if (canWalk) {
            walkTo(pet, targetX);
        } else {
            // Vertically stacked or gapped monitor: hop in with sparkles.
            spawnParticle("auto_awesome", "tertiary", pet.x + petSize * 0.5, pet.y + petSize * 0.3);
            pet.x = Math.max(topology.minX(dest), Math.min(topology.maxX(dest, petSize), targetX));
            pet.y = topology.ceilingY(dest) + 24;
            pet.vx = 0;
            pet.vy = 0;
            pet.onGround = false;
            pet.setAnim("fall");
            spawnParticle("auto_awesome", "primary", pet.x + petSize * 0.5, pet.y + petSize * 0.3);
        }
        pet.nextDecisionAt = Date.now() + 9000;
    }

    function sendToNextScreen(pet: PetAgent): void {
        if (!pet)
            return;
        const scope = scopeFor(pet);
        if (scope.length < 2)
            return;
        const cur = screenOf(pet, scope);
        const idx = scope.findIndex(s => s.name === cur.name);
        const next = scope[(idx + 1) % scope.length];
        movePetToScreen(pet, next, next.x + next.width / 2 - petSize / 2);
    }

    function spawnParticle(icon: string, colorRole: string, worldX: real, worldY: real): void {
        if (unloaded)
            return;
        if (particlesModel.count >= 36)
            particlesModel.remove(0);

        particlesModel.append({
            particleId: _nextParticleId++,
            icon,
            colorRole,
            worldX: worldX + (Math.random() - 0.5) * 28,
            worldY: worldY + (Math.random() - 0.5) * 10,
            vx: (Math.random() - 0.5) * 1.1,
            vy: -1.1 - Math.random() * 0.9,
            itemOpacity: 1,
            itemScale: 0.85 + Math.random() * 0.35,
            age: 0,
            lifetime: 0.95 + Math.random() * 0.45
        });
    }

    function petCat(pet: PetAgent, burstCount: int): void {
        if (!pet)
            return;
        pet.patCounter++;
        // Still on the way to the wall: without a target it would be moved there and never climb
        if (pet.climbing && pet.walkTargetActive)
            pet.climbing = false;
        pet.walkTargetActive = false;
        pet.walkTarget = -1;
        pet.chaseTargetId = -1;
        if (pet.isAvailable) {
            pet.vx = 0;
            pet.setAnim(Math.random() < 0.65 ? "happy" : "sit");
            pet.nextDecisionAt = Date.now() + 3200 + Math.random() * 2000;
        }
        const count = Math.max(1, burstCount || 3);
        for (let i = 0; i < count; i++)
            spawnParticle("favorite", i % 2 === 0 ? "primary" : "tertiary", pet.x + petSize * 0.5, pet.y + petSize * 0.25);
    }

    function dropTreat(worldX: real, worldY: real, kind: string, homeScreen: string): void {
        if (unloaded)
            return;
        const resolved = catalog.resolveTreatKind(kind);
        const meta = catalog.treatCatalog[resolved];

        if (treatsModel.count >= 6)
            treatsModel.remove(0);

        const treatId = _nextTreatId++;
        const resolvedHome = sharedMonitors ? "" : (homeScreen || "");
        treatsModel.append({
            treatId,
            homeScreen: resolvedHome,
            kind: resolved,
            anim: meta.anim,
            worldX,
            worldY,
            vy: -3.5,
            onGround: false,
            remainingSec: 3.4,
            createdAt: Date.now()
        });
        spawnParticle("auto_awesome", "tertiary", worldX, worldY - 12);

        const treatScr = topology.screenAt(worldX, worldY, topology.screens);
        const treatReachable = treatScr ? topology.horizontallyReachable(treatScr, topology.screens) : [];
        for (let i = 0; i < pets.length; i++) {
            const p = pets[i];
            if (!p.isAvailable)
                continue;
            if (!sharedMonitors && resolvedHome !== "" && p.homeScreen !== resolvedHome)
                continue;
            const pScr = screenOf(p, scopeFor(p));
            if (pScr && treatReachable.length > 0 && !treatReachable.some(s => s.name === pScr.name))
                continue;
            p.targetTreatId = treatId;
            p.chaseTargetId = -1;
        }
    }

    function feedNearPet(pet: PetAgent, kind: string): void {
        if (!pet)
            return;
        const scr = screenOf(pet, scopeFor(pet));
        if (!scr)
            return;

        const dir = pet.facingRight ? 1 : -1;
        let tx = pet.x + petSize * 0.5 + dir * petSize * 0.7;
        const lo = topology.minX(scr) + 32;
        const hi = scr.x + scr.width - scr.rightOffset - 32;
        if (tx < lo || tx > hi)
            tx = pet.x + petSize * 0.5 - dir * petSize * 0.7;
        tx = Math.max(lo, Math.min(hi, tx));
        const ty = Math.min(topology.floorY(scr, petSize) + petSize * 0.5, pet.y + petSize * 0.35);
        dropTreat(tx, ty, kind, pet.homeScreen);
    }

    function feedFocused(kind: string): void {
        const scr = topology.focusedScreen();
        if (!scr)
            return;
        dropTreat(scr.x + scr.width * (0.35 + Math.random() * 0.3), scr.y + scr.height * 0.35, kind, scr.name);
    }

    function summonToFocused(): void {
        const scr = topology.focusedScreen();
        if (!scr)
            return;
        for (let i = 0; i < pets.length; i++) {
            const p = pets[i];
            if (!sharedMonitors && p.homeScreen !== scr.name)
                continue;
            const spread = pets.length > 1 ? ((i - (pets.length - 1) / 2) * petSize * 0.8) : 0;
            const targetX = Math.max(topology.minX(scr) + 24, Math.min(topology.maxX(scr, petSize) - 24, scr.x + scr.width / 2 - petSize / 2 + spread));
            movePetToScreen(p, scr, targetX);
        }
    }

    function openMenu(pet: PetAgent, screenName: string, localX: real, localY: real): void {
        if (!pet)
            return;
        menuPetId = pet.petId;
        menuScreen = screenName;
        menuX = localX;
        menuY = localY;
    }

    function closeMenu(): void {
        menuPetId = -1;
        menuScreen = "";
    }

    function beginDrag(pet: PetAgent): void {
        if (!pet)
            return;
        closeMenu();
        pet.clearActivity();
        pet.dragging = true;
        pet.landUntil = 0;
        pet.vx = 0;
        pet.vy = 0;
        pet.dragPose = 0;
        pet.setAnim("drag");
    }

    function moveDrag(pet: PetAgent, worldX: real, worldY: real, dragVx: real, dragVy: real): void {
        if (!pet || !pet.dragging)
            return;
        const clamped = physics.clampDragPosition(worldX, worldY, scopeFor(pet), petSize);
        pet.x = clamped.x;
        pet.y = clamped.y;

        const pose = catalog.dragPoseFor(dragVx, dragVy);
        if (Math.abs(dragVx) > 2)
            pet.facingRight = dragVx > 0;
        if (pose !== pet.dragPose) {
            pet.dragPose = pose;
            pet.frameIndex = pose;
        }
    }

    function endDrag(pet: PetAgent, dragVx: real, dragVy: real, wasClick: bool): void {
        if (!pet)
            return;
        pet.dragging = false;

        if (wasClick && interactionsEnabled) {
            const scr = screenOf(pet, scopeFor(pet));
            if (scr && Math.abs(pet.y - topology.floorY(scr, petSize)) < 6) {
                pet.y = topology.floorY(scr, petSize);
                pet.onGround = true;
                pet.vx = 0;
                pet.vy = 0;
            }
            petCat(pet, 3);
            return;
        }

        pet.clearActivity();
        pet.vx = Math.max(-20, Math.min(20, dragVx * 2));
        pet.vy = Math.max(-20, Math.min(20, dragVy * 2));
        if (Math.abs(pet.vx) < 1)
            pet.vx = 0;
        if (Math.abs(pet.vy) < 1)
            pet.vy = 0;
        pet.onGround = false;
        pet.setAnim(pet.vy < -2 ? "jump" : "fall");
    }

    function reachablePeers(pet: PetAgent): var {
        const reachable = reachableFor(pet);
        const scope = scopeFor(pet);
        const list = [];
        for (let i = 0; i < pets.length; i++) {
            const other = pets[i];
            if (other.petId === pet.petId || !other.placed || other.dragging)
                continue;
            if (!sharedMonitors && other.homeScreen !== pet.homeScreen)
                continue;
            const otherScr = screenOf(other, scope);
            if (otherScr && !reachable.some(s => s.name === otherScr.name))
                continue;
            list.push(other);
        }
        return list;
    }

    function findBestTreat(pet: PetAgent): var {
        const reachable = reachableFor(pet);
        const scope = scopeFor(pet);
        let best = null;
        let bestDist = Infinity;
        for (let i = 0; i < treatsModel.count; i++) {
            const t = treatsModel.get(i);
            if (!sharedMonitors && t.homeScreen !== "" && t.homeScreen !== pet.homeScreen)
                continue;
            const tScr = topology.screenAt(t.worldX, t.worldY, scope);
            if (tScr && !reachable.some(s => s.name === tScr.name))
                continue;
            const d = Math.abs((pet.x + petSize / 2) - t.worldX);
            if (d < bestDist) {
                bestDist = d;
                best = t;
            }
        }
        return best;
    }

    function decideBehavior(pet: PetAgent, now: double): void {
        pet.nextDecisionAt = now + 3500 + Math.random() * 4500;
        if (!pet.isAvailable)
            return;

        const treat = findBestTreat(pet);
        if (treat) {
            pet.targetTreatId = treat.treatId;
            return;
        }

        if (interactionsEnabled && now >= pet.socialCooldownUntil) {
            const peers = reachablePeers(pet);
            if (peers.length > 0 && Math.random() < 0.18) {
                pet.chaseTargetId = peers[Math.floor(Math.random() * peers.length)].petId;
                pet.walkTargetActive = false;
                return;
            }
        }

        const roll = Math.random();
        if (roll < 0.18)
            pet.setAnim(catalog.pickIdleAnim());
        else if (roll < 0.44)
            walkRandom(pet);
        else if (roll < 0.54)
            pet.setAnim(catalog.pickSnackAnim());
        else if (roll < 0.64)
            pet.setAnim("pizza");
        else if (roll < 0.80)
            startClimb(pet);
        else if (roll < 0.89)
            hopPet(pet, NaN);
        else
            pet.setAnim("sad");
    }

    function tickTreats(dt: real, timeScale: real, now: double): void {
        if (treatsModel.count === 0 || topology.screens.length === 0)
            return;

        for (let i = treatsModel.count - 1; i >= 0; i--) {
            const t = treatsModel.get(i);
            const treatId = t.treatId;
            let eaters = 0;
            for (let j = 0; j < pets.length; j++) {
                if (pets[j].eatingTreatId === treatId)
                    eaters++;
            }

            const scope = topology.scopeFor(sharedMonitors, t.homeScreen);
            const next = physics.stepTreat(t, dt, timeScale, scope, eaters, now);
            if (next) {
                treatsModel.set(i, next);
            } else {
                for (let j = 0; j < pets.length; j++) {
                    const p = pets[j];
                    if (p.eatingTreatId === treatId) {
                        p.eatingTreatId = -1;
                        p.targetTreatId = -1;
                        p.patCounter++;
                        p.setAnim("happy");
                        p.nextDecisionAt = now + 2600 + Math.random() * 2200;
                        spawnParticle("favorite", "primary", p.x + petSize * 0.5, p.y + petSize * 0.2);
                    } else if (p.targetTreatId === treatId) {
                        p.targetTreatId = -1;
                    }
                }
                treatsModel.remove(i);
            }
        }
    }

    function tickParticles(dt: real, timeScale: real): void {
        if (particlesModel.count === 0)
            return;

        for (let i = particlesModel.count - 1; i >= 0; i--) {
            const p = particlesModel.get(i);
            const next = physics.stepParticle(p, dt, timeScale);
            if (next)
                particlesModel.set(i, next);
            else
                particlesModel.remove(i);
        }
    }

    function resolvePetSeparation(timeScale: real): void {
        if (pets.length < 2)
            return;

        const minSpacing = petSize * 0.62;
        const maxPush = 2.4 * timeScale;

        for (let i = 0; i < pets.length; i++) {
            const a = pets[i];
            if (!a.placed || a.dragging || !a.onGround || a.climbing || a.ceilingWalk)
                continue;

            for (let j = i + 1; j < pets.length; j++) {
                const b = pets[j];
                if (!b.placed || b.dragging || !b.onGround || b.climbing || b.ceilingWalk)
                    continue;
                if (!sharedMonitors && a.homeScreen !== b.homeScreen)
                    continue;
                if (Math.abs(a.y - b.y) > petSize * 0.45)
                    continue;

                const dx = b.x - a.x;
                const dist = Math.abs(dx);
                if (dist >= minSpacing)
                    continue;

                const dir = dist > 0.5 ? Math.sign(dx) : (a.petId < b.petId ? 1 : -1);
                const push = Math.min(maxPush, (minSpacing - dist) * 0.35);

                const aEating = a.eatingTreatId >= 0;
                const bEating = b.eatingTreatId >= 0;
                const aShare = (aEating && !bEating) ? 0 : (!aEating && bEating ? 1 : 0.5);
                const bShare = 1 - aShare;

                if (aShare > 0) {
                    const aScope = scopeFor(a);
                    const aScr = screenOf(a, aScope);
                    if (aScr) {
                        let nextAx = a.x - dir * push * aShare;
                        if (!topology.neighborOnSide(aScr, "left", aScope, 0))
                            nextAx = Math.max(topology.minX(aScr), nextAx);
                        if (!topology.neighborOnSide(aScr, "right", aScope, 0))
                            nextAx = Math.min(topology.maxX(aScr, petSize), nextAx);
                        a.x = nextAx;
                    }
                }

                if (bShare > 0) {
                    const bScope = scopeFor(b);
                    const bScr = screenOf(b, bScope);
                    if (bScr) {
                        let nextBx = b.x + dir * push * bShare;
                        if (!topology.neighborOnSide(bScr, "left", bScope, 0))
                            nextBx = Math.max(topology.minX(bScr), nextBx);
                        if (!topology.neighborOnSide(bScr, "right", bScope, 0))
                            nextBx = Math.min(topology.maxX(bScr, petSize), nextBx);
                        b.x = nextBx;
                    }
                }
            }
        }
    }

    function tickSocial(now: double): void {
        if (!interactionsEnabled || pets.length < 2)
            return;

        for (let i = 0; i < pets.length; i++) {
            const a = pets[i];
            if (!a.isAvailable || a.targetTreatId >= 0 || now < a.socialCooldownUntil)
                continue;

            for (let j = i + 1; j < pets.length; j++) {
                const b = pets[j];
                if (!b.isAvailable || b.targetTreatId >= 0 || now < b.socialCooldownUntil)
                    continue;
                if (!sharedMonitors && a.homeScreen !== b.homeScreen)
                    continue;

                const dx = (b.x + petSize / 2) - (a.x + petSize / 2);
                if (Math.abs(dx) > petSize * 0.78 || Math.abs(b.y - a.y) > petSize * 0.45)
                    continue;

                const aChasedB = a.chaseTargetId === b.petId;
                const chasing = aChasedB || b.chaseTargetId === a.petId;
                if (!chasing && !a.walkTargetActive && !b.walkTargetActive)
                    continue;

                const cooldown = now + 11000 + Math.random() * 6000;
                a.socialCooldownUntil = cooldown;
                b.socialCooldownUntil = cooldown;
                a.clearActivity();
                b.clearActivity();
                a.vx = 0;
                b.vx = 0;
                a.facingRight = dx >= 0;
                b.facingRight = dx < 0;

                const midX = (a.x + b.x + petSize) / 2;
                const midY = Math.min(a.y, b.y) + petSize * 0.2;

                if (chasing && Math.random() < 0.5) {
                    const tagger = aChasedB ? a : b;
                    const tagged = tagger === a ? b : a;
                    tagger.setAnim("happy");
                    tagger.patCounter++;
                    tagger.nextDecisionAt = now + 2600;
                    hopPet(tagged, (tagged.x >= tagger.x ? 1 : -1) * (1.8 + Math.random() * 1.4));
                    spawnParticle("auto_awesome", "tertiary", midX, midY);
                } else if (Math.random() < 0.45) {
                    a.setAnim("sit");
                    b.setAnim("flat");
                    a.nextDecisionAt = now + 5500 + Math.random() * 3500;
                    b.nextDecisionAt = now + 5500 + Math.random() * 3500;
                    spawnParticle("bedtime", "secondary", midX, midY);
                } else {
                    a.setAnim("happy");
                    b.setAnim("happy");
                    a.patCounter++;
                    b.patCounter++;
                    a.nextDecisionAt = now + 3000 + Math.random() * 2000;
                    b.nextDecisionAt = now + 3000 + Math.random() * 2000;
                    spawnParticle("favorite", "primary", midX, midY);
                }
                break;
            }
        }
    }

    function tickPet(pet: PetAgent, dt: real, timeScale: real, now: double): void {
        if (!pet.placed)
            return;

        if (!pet.dragging) {
            pet.animElapsedMs += dt * 1000;
            const step = catalog.animInterval(pet.currentAnim);
            if (pet.animElapsedMs >= step) {
                pet.animElapsedMs = pet.animElapsedMs % step;
                pet.frameIndex++;
            }
        }

        if (pet.dragging)
            return;

        const scope = scopeFor(pet);
        const scr = screenOf(pet, scope);
        if (!scr)
            return;

        if (pet.landUntil > 0 && now >= pet.landUntil) {
            pet.landUntil = 0;
            if (pet.isAvailable && !pet.walkTargetActive && pet.targetTreatId < 0 && pet.chaseTargetId < 0)
                pet.setAnim(catalog.pickIdleAnim());
        }

        if (now >= pet.nextDecisionAt)
            decideBehavior(pet, now);

        if (interactionsEnabled && pet.isAvailable && pet.targetTreatId < 0 && pet.currentAnim === "flat" && now >= pet.napParticleAt) {
            pet.napParticleAt = now + 2600 + Math.random() * 2400;
            if (Math.random() < 0.35)
                spawnParticle("bedtime", "secondary", pet.x + petSize * 0.55, pet.y + petSize * 0.25);
        }

        // Eating an active treat.
        if (pet.eatingTreatId >= 0) {
            const t = treatById(pet.eatingTreatId);
            if (!t) {
                pet.eatingTreatId = -1;
            } else {
                pet.vx = 0;
                pet.facingRight = t.worldX >= pet.x + petSize / 2;
                pet.setAnim(t.anim);
                if (now >= pet.treatParticleAt) {
                    pet.treatParticleAt = now + 900;
                    spawnParticle("auto_awesome", "tertiary", pet.x + petSize * 0.5, pet.y + petSize * 0.22);
                }
                return;
            }
        }

        // Steering toward a targeted treat.
        if (pet.targetTreatId >= 0 && pet.isAvailable) {
            const t = treatById(pet.targetTreatId);
            if (!t) {
                pet.targetTreatId = -1;
            } else {
                let firstPet = null;
                let slot = 0;
                for (let j = 0; j < pets.length; j++) {
                    const other = pets[j];
                    const onTreat = other.targetTreatId === t.treatId || other.eatingTreatId === t.treatId;
                    if (!onTreat)
                        continue;
                    if (!firstPet)
                        firstPet = other;
                    if (other.petId === pet.petId)
                        break;
                    slot++;
                }
                const baseSide = firstPet && (firstPet.x + petSize / 2 > t.worldX) ? 1 : -1;
                const side = (slot % 2 === 0) ? baseSide : -baseSide;
                const tier = Math.floor(slot / 2);
                const rawGoalX = t.worldX + side * petSize * (0.38 + tier * 0.55) - petSize / 2;
                const tScr = topology.screenAt(t.worldX, t.worldY, scope) ?? scr;
                const goalX = Math.max(topology.minX(tScr), Math.min(topology.maxX(tScr, petSize), rawGoalX));
                if (Math.abs(goalX - pet.x) < 12) {
                    pet.vx = 0;
                    pet.walkTargetActive = false;
                    pet.facingRight = t.worldX >= pet.x + petSize / 2;
                    if (t.onGround) {
                        pet.eatingTreatId = t.treatId;
                        pet.treatParticleAt = now + 400;
                        pet.setAnim(t.anim);
                    } else {
                        pet.setAnim("happy");
                    }
                    return;
                }
                pet.walkTarget = goalX;
                pet.walkTargetActive = true;
            }
        }

        // Steering toward a social buddy.
        if (pet.chaseTargetId >= 0 && pet.isAvailable && pet.targetTreatId < 0) {
            const buddy = petById(pet.chaseTargetId);
            if (!buddy || !buddy.placed || buddy.dragging || buddy.climbing || buddy.ceilingWalk) {
                pet.chaseTargetId = -1;
            } else {
                const offset = (pet.x <= buddy.x ? -1 : 1) * petSize * 0.72;
                pet.walkTarget = buddy.x + offset;
                pet.walkTargetActive = true;
            }
        }

        if (pet.climbing && !pet.walkTargetActive) {
            physics.stepWallClimb(pet, timeScale, scr, scope, artScale, petSize);
            return;
        }

        if (pet.ceilingWalk) {
            physics.stepCeilingWalk(pet, timeScale, scr, scope, artScale, petSize);
            return;
        }

        const justLanded = physics.stepMotion(pet, timeScale, scr, scope, petSize, now);
        if (justLanded && !pet.walkTargetActive && Math.random() < 0.15 * timeScale)
            walkRandom(pet);
    }

    onCountSettingChanged: syncPets()
    onSharedMonitorsChanged: syncPets()

    Component.onCompleted: Hooks.setValue("desktoppet.world", root.owner, root)
    Component.onDestruction: shutdown()

    ListModel {
        id: treatsModel
    }

    ListModel {
        id: particlesModel
    }

    Connections {
        function onRevisionChanged(): void {
            root.syncPets();
        }

        function onScreenRemoved(name: string): void {
            if (root.menuScreen === name)
                root.closeMenu();
        }

        target: root.topology
    }

    FrameAnimation {
        running: !root.unloaded && root.topology.screens.length > 0 && (root.pets.length > 0 || treatsModel.count > 0 || particlesModel.count > 0)
        onTriggered: {
            const dt = Math.min(frameTime, 0.05);
            const timeScale = dt / 0.030;
            const now = Date.now();
            root.tickTreats(dt, timeScale, now);
            for (let i = 0; i < root.pets.length; i++)
                root.tickPet(root.pets[i], dt, timeScale, now);
            root.resolvePetSeparation(timeScale);
            root.tickSocial(now);
            root.tickParticles(dt, timeScale);
        }
    }

    // `qs -c caelestia ipc call desktoppet feed donut` and friends; owned by this single entry point.
    IpcHandler {
        function pet(): void {
            for (let i = 0; i < root.pets.length; i++)
                root.petCat(root.pets[i], 3);
        }

        function feed(kind: string): void {
            root.feedFocused(kind);
        }

        function summon(): void {
            root.summonToFocused();
        }

        function hop(): void {
            for (let i = 0; i < root.pets.length; i++)
                root.hopPet(root.pets[i], NaN);
        }

        target: "desktoppet"
    }

    Component {
        id: petAgentComp

        PetAgent {}
    }
}
