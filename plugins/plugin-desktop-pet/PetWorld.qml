pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import deeadly137.desktoppet

// World coordinator owning live pet, treat, and particle collections, AI/social orchestration,
// user actions, and right-click menu state. Delegates static data to PetCatalog, monitor math
// to ScreenTopology, and per-frame kinematics to PetPhysics.
Singleton {
    id: root

    readonly property real artScale: Math.max(0.25, Math.min(4, scaleSetting))
    readonly property real petSize: PetCatalog.baseSize * artScale

    // Plugin-wide settings bound from DesktopPet instances.
    property int countSetting: 1
    property real scaleSetting: 1
    property bool sharedMonitors: true
    property bool interactionsEnabled: true

    // Live simulation entities.
    property list<PetAgent> pets: []
    property list<PetTreat> treats: []
    property list<PetParticle> particles: []

    // Active right-click menu state (at most one open across all screens).
    property int menuPetId: -1
    property string menuScreen: ""
    property real menuX: 0
    property real menuY: 0

    property int _nextPetId: 1
    property int _nextTreatId: 1
    property int _nextParticleId: 1

    function scopeFor(pet: PetAgent): var {
        return ScreenTopology.scopeFor(sharedMonitors, pet ? pet.homeScreen : "");
    }

    function screenOf(pet: PetAgent, scope: var): var {
        return ScreenTopology.screenAt(pet.x + petSize / 2, pet.y + petSize / 2, scope);
    }

    function reachableFor(pet: PetAgent): var {
        const scope = scopeFor(pet);
        const cur = screenOf(pet, scope);
        if (!cur)
            return [];
        return sharedMonitors ? ScreenTopology.horizontallyReachable(cur, scope) : [cur];
    }

    function petById(id: int): PetAgent {
        for (let i = 0; i < pets.length; i++) {
            if (pets[i].petId === id)
                return pets[i];
        }
        return null;
    }

    function treatById(id: int): PetTreat {
        for (let i = 0; i < treats.length; i++) {
            if (treats[i].treatId === id)
                return treats[i];
        }
        return null;
    }

    function destroyAll(items: var): void {
        for (let i = 0; i < items.length; i++)
            items[i].destroy();
    }

    function syncPets(): void {
        const screens = ScreenTopology.screens;
        if (screens.length === 0)
            return;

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

        const lo = ScreenTopology.minX(scr) + 50;
        const hi = ScreenTopology.maxX(scr, petSize) - 50;
        pet.clearActivity();
        pet.x = hi > lo ? lo + Math.random() * (hi - lo) : (ScreenTopology.minX(scr) + ScreenTopology.maxX(scr, petSize)) / 2;
        pet.y = ScreenTopology.floorY(scr, petSize);
        pet.vx = 0;
        pet.vy = 0;
        pet.onGround = true;
        pet.placed = true;
        pet.setAnim(PetCatalog.pickIdleAnim());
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
        const lo = ScreenTopology.minX(dest) + margin;
        const hi = ScreenTopology.maxX(dest, petSize) - margin;
        const targetX = hi > lo ? lo + Math.random() * (hi - lo) : (ScreenTopology.minX(dest) + ScreenTopology.maxX(dest, petSize)) / 2;
        walkTo(pet, targetX);
    }

    function startClimb(pet: PetAgent): void {
        const walls = ScreenTopology.outerWalls(reachableFor(pet), petSize);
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
        pet.vy = -7 - Math.random() * 3;
        pet.vx = isNaN(vxOverride) ? (Math.random() - 0.5) * 6 : vxOverride;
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
            pet.x = Math.max(ScreenTopology.minX(dest), Math.min(ScreenTopology.maxX(dest, petSize), targetX));
            pet.y = ScreenTopology.ceilingY(dest) + 24;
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
        if (particles.length >= 36) {
            const oldest = particles[0];
            particles = particles.slice(1);
            oldest.destroy();
        }
        const p = petParticleComp.createObject(root, {
            particleId: _nextParticleId++,
            icon,
            colorRole,
            x: worldX + (Math.random() - 0.5) * 28,
            y: worldY + (Math.random() - 0.5) * 10,
            vx: (Math.random() - 0.5) * 1.1,
            vy: -1.1 - Math.random() * 0.9,
            opacity: 1,
            scale: 0.85 + Math.random() * 0.35,
            age: 0,
            lifetime: 0.95 + Math.random() * 0.45
        });
        particles = [...particles, p];
    }

    function petCat(pet: PetAgent, burstCount: int): void {
        if (!pet)
            return;
        pet.patCounter++;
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
        const resolved = PetCatalog.resolveTreatKind(kind);
        const meta = PetCatalog.treatCatalog[resolved];

        if (treats.length >= 6) {
            const oldest = treats[0];
            treats = treats.slice(1);
            oldest.destroy();
        }

        const t = petTreatComp.createObject(root, {
            treatId: _nextTreatId++,
            homeScreen: sharedMonitors ? "" : (homeScreen || ""),
            kind: resolved,
            anim: meta.anim,
            x: worldX,
            y: worldY,
            vy: -3.5,
            onGround: false,
            remainingSec: 3.4,
            createdAt: Date.now()
        });
        treats = [...treats, t];
        spawnParticle("auto_awesome", "tertiary", worldX, worldY - 12);

        const treatScr = ScreenTopology.screenAt(worldX, worldY, ScreenTopology.screens);
        const treatReachable = treatScr ? ScreenTopology.horizontallyReachable(treatScr, ScreenTopology.screens) : [];
        for (let i = 0; i < pets.length; i++) {
            const p = pets[i];
            if (!p.isAvailable)
                continue;
            if (!sharedMonitors && t.homeScreen !== "" && p.homeScreen !== t.homeScreen)
                continue;
            const pScr = screenOf(p, scopeFor(p));
            if (pScr && treatReachable.length > 0 && !treatReachable.some(s => s.name === pScr.name))
                continue;
            p.targetTreatId = t.treatId;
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
        const lo = ScreenTopology.minX(scr) + 32;
        const hi = scr.x + scr.width - scr.rightOffset - 32;
        if (tx < lo || tx > hi)
            tx = pet.x + petSize * 0.5 - dir * petSize * 0.7;
        tx = Math.max(lo, Math.min(hi, tx));
        const ty = Math.min(ScreenTopology.floorY(scr, petSize) + petSize * 0.5, pet.y + petSize * 0.35);
        dropTreat(tx, ty, kind, pet.homeScreen);
    }

    function feedFocused(kind: string): void {
        const scr = ScreenTopology.focusedScreen();
        if (!scr)
            return;
        dropTreat(scr.x + scr.width * (0.35 + Math.random() * 0.3), scr.y + scr.height * 0.35, kind, scr.name);
    }

    function summonToFocused(): void {
        const scr = ScreenTopology.focusedScreen();
        if (!scr)
            return;
        for (let i = 0; i < pets.length; i++) {
            const p = pets[i];
            if (!sharedMonitors && p.homeScreen !== scr.name)
                continue;
            const spread = pets.length > 1 ? ((i - (pets.length - 1) / 2) * petSize * 0.8) : 0;
            const targetX = Math.max(ScreenTopology.minX(scr) + 24, Math.min(ScreenTopology.maxX(scr, petSize) - 24, scr.x + scr.width / 2 - petSize / 2 + spread));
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
        const clamped = PetPhysics.clampDragPosition(worldX, worldY, scopeFor(pet), petSize);
        pet.x = clamped.x;
        pet.y = clamped.y;

        const pose = PetCatalog.dragPoseFor(dragVx, dragVy);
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
            if (scr && Math.abs(pet.y - ScreenTopology.floorY(scr, petSize)) < 6) {
                pet.y = ScreenTopology.floorY(scr, petSize);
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

    function findBestTreat(pet: PetAgent): PetTreat {
        const reachable = reachableFor(pet);
        const scope = scopeFor(pet);
        let best = null;
        let bestDist = Infinity;
        for (let i = 0; i < treats.length; i++) {
            const t = treats[i];
            if (!sharedMonitors && t.homeScreen !== "" && t.homeScreen !== pet.homeScreen)
                continue;
            const tScr = ScreenTopology.screenAt(t.x, t.y, scope);
            if (tScr && !reachable.some(s => s.name === tScr.name))
                continue;
            const d = Math.abs((pet.x + petSize / 2) - t.x);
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
            pet.setAnim(PetCatalog.pickIdleAnim());
        else if (roll < 0.44)
            walkRandom(pet);
        else if (roll < 0.54)
            pet.setAnim(PetCatalog.pickSnackAnim());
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
        if (treats.length === 0 || ScreenTopology.screens.length === 0)
            return;

        const survivors = [];
        const expired = [];
        for (let i = 0; i < treats.length; i++) {
            const t = treats[i];
            let eaters = 0;
            for (let j = 0; j < pets.length; j++) {
                if (pets[j].eatingTreatId === t.treatId)
                    eaters++;
            }

            const scope = ScreenTopology.scopeFor(sharedMonitors, t.homeScreen);
            if (PetPhysics.stepTreat(t, dt, timeScale, scope, eaters, now)) {
                survivors.push(t);
            } else {
                for (let j = 0; j < pets.length; j++) {
                    const p = pets[j];
                    if (p.eatingTreatId === t.treatId) {
                        p.eatingTreatId = -1;
                        p.targetTreatId = -1;
                        p.patCounter++;
                        p.setAnim("happy");
                        p.nextDecisionAt = now + 2600 + Math.random() * 2200;
                        spawnParticle("favorite", "primary", p.x + petSize * 0.5, p.y + petSize * 0.2);
                    } else if (p.targetTreatId === t.treatId) {
                        p.targetTreatId = -1;
                    }
                }
                expired.push(t);
            }
        }
        if (expired.length > 0) {
            treats = survivors;
            destroyAll(expired);
        }
    }

    function tickParticles(dt: real, timeScale: real): void {
        if (particles.length === 0)
            return;

        const survivors = [];
        const expired = [];
        for (let i = 0; i < particles.length; i++) {
            const p = particles[i];
            if (PetPhysics.stepParticle(p, dt, timeScale))
                survivors.push(p);
            else
                expired.push(p);
        }
        if (expired.length > 0) {
            particles = survivors;
            destroyAll(expired);
        }
    }

    function tickSocial(now: double): void {
        if (!interactionsEnabled || pets.length < 2)
            return;

        for (let i = 0; i < pets.length; i++) {
            const a = pets[i];
            if (!a.isAvailable || now < a.socialCooldownUntil)
                continue;

            for (let j = i + 1; j < pets.length; j++) {
                const b = pets[j];
                if (!b.isAvailable || now < b.socialCooldownUntil)
                    continue;
                if (!sharedMonitors && a.homeScreen !== b.homeScreen)
                    continue;

                const dx = (b.x + petSize / 2) - (a.x + petSize / 2);
                if (Math.abs(dx) > petSize * 1.05 || Math.abs(b.y - a.y) > petSize * 0.5)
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
                    hopPet(tagged, (tagged.x >= tagger.x ? 1 : -1) * (3 + Math.random() * 2.5));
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
            const step = PetCatalog.animInterval(pet.currentAnim);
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
            if (pet.isAvailable)
                pet.setAnim(PetCatalog.pickIdleAnim());
        }

        if (now >= pet.nextDecisionAt)
            decideBehavior(pet, now);

        if (interactionsEnabled && pet.isAvailable && pet.currentAnim === "flat" && now >= pet.napParticleAt) {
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
                pet.facingRight = t.x >= pet.x + petSize / 2;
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
                const offset = (pet.x + petSize / 2 <= t.x ? -1 : 1) * petSize * 0.36;
                const goalX = t.x + offset - petSize / 2;
                if (Math.abs(goalX - pet.x) < 12 && t.onGround) {
                    pet.vx = 0;
                    pet.walkTargetActive = false;
                    pet.eatingTreatId = t.treatId;
                    pet.facingRight = t.x >= pet.x + petSize / 2;
                    pet.treatParticleAt = now + 400;
                    pet.setAnim(t.anim);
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
            PetPhysics.stepWallClimb(pet, timeScale, scr, scope, artScale, petSize);
            return;
        }

        if (pet.ceilingWalk) {
            PetPhysics.stepCeilingWalk(pet, timeScale, scr, scope, artScale, petSize);
            return;
        }

        const justLanded = PetPhysics.stepMotion(pet, timeScale, scr, scope, petSize, now);
        if (justLanded && !pet.walkTargetActive && Math.random() < 0.15 * timeScale)
            walkRandom(pet);
    }

    onCountSettingChanged: syncPets()
    onSharedMonitorsChanged: syncPets()

    Connections {
        function onRevisionChanged(): void {
            root.syncPets();
        }

        function onScreenRemoved(name: string): void {
            if (root.menuScreen === name)
                root.closeMenu();
        }

        target: ScreenTopology
    }

    FrameAnimation {
        running: root.pets.length > 0 || root.treats.length > 0 || root.particles.length > 0
        onTriggered: {
            const dt = Math.min(frameTime, 0.05);
            const timeScale = dt / 0.030;
            const now = Date.now();
            root.tickTreats(dt, timeScale, now);
            for (let i = 0; i < root.pets.length; i++)
                root.tickPet(root.pets[i], dt, timeScale, now);
            root.tickSocial(now);
            root.tickParticles(dt, timeScale);
        }
    }

    Component {
        id: petAgentComp

        PetAgent {}
    }

    Component {
        id: petTreatComp

        PetTreat {}
    }

    Component {
        id: petParticleComp

        PetParticle {}
    }
}
