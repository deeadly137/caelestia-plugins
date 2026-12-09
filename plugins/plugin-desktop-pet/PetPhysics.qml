pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import deeadly137.desktoppet

// Pure per-frame kinematics and collision stepper for pets, treats, and particles.
// Decoupled from collection lifecycle and high-level social AI (which live in PetWorld).
Singleton {
    id: root

    function stepParticle(p: PetParticle, dt: real, timeScale: real): bool {
        p.age += dt;
        if (p.age >= p.lifetime)
            return false;

        p.x += p.vx * timeScale;
        p.y += p.vy * timeScale;
        p.vy *= Math.pow(0.97, timeScale);

        const t = p.age / p.lifetime;
        p.opacity = t < 0.2 ? t / 0.2 : Math.max(0, 1 - (t - 0.2) / 0.8);
        p.scale = 0.85 + Math.sin(Math.min(1, t * 2) * Math.PI * 0.5) * 0.25;
        return true;
    }

    function stepTreat(t: PetTreat, dt: real, timeScale: real, scope: var, eaters: int, now: double): bool {
        const scr = ScreenTopology.screenAt(t.x, t.y, scope);
        if (scr && !t.onGround) {
            t.vy += PetCatalog.gravity * 0.75 * timeScale;
            t.y += t.vy * timeScale;
            const groundY = scr.y + scr.height - scr.borderThickness - scr.floorOffset - 22;
            if (t.y >= groundY) {
                t.y = groundY;
                if (Math.abs(t.vy) > 2.5) {
                    t.vy = -Math.abs(t.vy) * 0.4;
                } else {
                    t.vy = 0;
                    t.onGround = true;
                }
            }
        }

        if (eaters > 0)
            t.remainingSec -= dt * (1 + (eaters - 1) * 0.45);

        return t.remainingSec > 0 && (eaters > 0 || (now - t.createdAt) <= 30000);
    }

    function clampDragPosition(worldX: real, worldY: real, screens: var, spriteSize: real): point {
        const scr = ScreenTopology.screenAt(worldX + spriteSize / 2, worldY + spriteSize / 2, screens);
        if (!scr)
            return Qt.point(worldX, worldY);

        const hasLeft = ScreenTopology.neighborOnSide(scr, "left", screens, 0) !== null;
        const hasRight = ScreenTopology.neighborOnSide(scr, "right", screens, 0) !== null;

        let clampedX = worldX;
        if (!hasLeft)
            clampedX = Math.max(ScreenTopology.minX(scr), clampedX);
        if (!hasRight)
            clampedX = Math.min(ScreenTopology.maxX(scr, spriteSize), clampedX);

        const clampedY = Math.max(ScreenTopology.ceilingY(scr), Math.min(ScreenTopology.floorY(scr, spriteSize), worldY));
        return Qt.point(clampedX, clampedY);
    }

    function stepWallClimb(pet: PetAgent, timeScale: real, scr: var, screens: var, artScale: real, spriteSize: real): void {
        const minX = ScreenTopology.minX(scr);
        const maxX = ScreenTopology.maxX(scr, spriteSize);
        const ceilingY = ScreenTopology.ceilingY(scr);

        pet.y += pet.vy * timeScale;
        pet.x = pet.climbDir < 0 ? minX - PetCatalog.climbArtOffset * artScale : maxX + PetCatalog.climbArtOffset * artScale;

        if (pet.y <= ceilingY) {
            pet.y = ceilingY - PetCatalog.ceilingLift * artScale;
            pet.climbing = false;
            pet.ceilingWalk = true;

            let targetScr = scr;
            const aligned = ScreenTopology.neighborOnSide(scr, pet.climbDir < 0 ? "right" : "left", screens, 48);
            if (aligned && Math.random() < 0.5)
                targetScr = aligned;

            const lo = ScreenTopology.minX(targetScr) + 60;
            const hi = ScreenTopology.maxX(targetScr, spriteSize) - 60;
            pet.walkTarget = hi > lo ? lo + Math.random() * (hi - lo) : (ScreenTopology.minX(targetScr) + ScreenTopology.maxX(targetScr, spriteSize)) / 2;
            pet.walkTargetActive = true;
            pet.setAnim("ceiling");
        }
    }

    function stepCeilingWalk(pet: PetAgent, timeScale: real, scr: var, screens: var, artScale: real, spriteSize: real): void {
        if (!pet.walkTargetActive) {
            pet.ceilingWalk = false;
            pet.onGround = false;
            pet.vy = 2;
            pet.vx = 0;
            pet.setAnim("jump");
            return;
        }

        const dxc = pet.walkTarget - pet.x;
        if (Math.abs(dxc) < 6) {
            pet.walkTargetActive = false;
            pet.walkTarget = -1;
            pet.ceilingWalk = false;
            pet.onGround = false;
            pet.vy = 2;
            pet.vx = (Math.random() < 0.5 ? -1 : 1) * (1.5 + Math.random() * 2);
            pet.setAnim("jump");
            return;
        }

        pet.vx = Math.sign(dxc) * PetCatalog.ceilingWalkSpeed;
        pet.facingRight = pet.vx > 0;
        let nextX = pet.x + pet.vx * timeScale;

        const minX = ScreenTopology.minX(scr);
        const maxX = ScreenTopology.maxX(scr, spriteSize);
        const ceilLeft = ScreenTopology.neighborOnSide(scr, "left", screens, 48);
        const ceilRight = ScreenTopology.neighborOnSide(scr, "right", screens, 48);
        if (!ceilLeft && nextX < minX) {
            nextX = minX;
            pet.walkTargetActive = false;
        } else if (!ceilRight && nextX > maxX) {
            nextX = maxX;
            pet.walkTargetActive = false;
        }

        pet.x = nextX;
        const nextScr = ScreenTopology.screenAt(pet.x + spriteSize / 2, pet.y + spriteSize / 2, screens);
        if (nextScr)
            pet.y = ScreenTopology.ceilingY(nextScr) - PetCatalog.ceilingLift * artScale;
    }

    // Steps ground walking, airborne gravity, outer-wall bouncing, and bezel floor transitions.
    // Returns true if the pet just landed and is eligible for an immediate post-landing walk roll.
    function stepMotion(pet: PetAgent, timeScale: real, scr: var, screens: var, spriteSize: real, now: double): bool {
        const minX = ScreenTopology.minX(scr);
        const maxX = ScreenTopology.maxX(scr, spriteSize);
        const leftNeighbor = ScreenTopology.neighborOnSide(scr, "left", screens, 0);
        const rightNeighbor = ScreenTopology.neighborOnSide(scr, "right", screens, 0);

        if (!pet.onGround) {
            pet.vy += PetCatalog.gravity * timeScale;
            pet.vx *= Math.pow(0.98, timeScale);
            if (pet.vy > 0 && pet.currentAnim !== "fall")
                pet.setAnim("fall");
        }

        if (pet.walkTargetActive) {
            const dx = pet.walkTarget - pet.x;
            const atOuterWall = pet.climbing && ((pet.climbDir < 0 && !leftNeighbor && pet.x <= minX + 2) || (pet.climbDir > 0 && !rightNeighbor && pet.x >= maxX - 2));
            if (Math.abs(dx) < 8 || atOuterWall) {
                pet.walkTargetActive = false;
                pet.walkTarget = -1;
                pet.vx = 0;

                if (pet.climbing) {
                    pet.setAnim("climb");
                    pet.vy = -PetCatalog.climbSpeed;
                    pet.onGround = false;
                    pet.facingRight = pet.climbDir > 0;
                } else {
                    pet.setAnim(PetCatalog.pickIdleAnim());
                }
            } else {
                const speed = (pet.targetTreatId >= 0 || pet.chaseTargetId >= 0) ? PetCatalog.excitedWalkSpeed : PetCatalog.walkSpeed;
                pet.vx = Math.sign(dx) * speed;
                pet.facingRight = pet.vx > 0;
                pet.setAnim("walk");
            }
        }

        pet.x += pet.vx * timeScale;
        pet.y += pet.vy * timeScale;

        const postScr = ScreenTopology.screenAt(pet.x + spriteSize / 2, pet.y + spriteSize / 2, screens) ?? scr;
        const postMinX = ScreenTopology.minX(postScr);
        const postMaxX = ScreenTopology.maxX(postScr, spriteSize);
        const postFloorY = ScreenTopology.floorY(postScr, spriteSize);
        const postCeilingY = ScreenTopology.ceilingY(postScr);
        const postLeft = ScreenTopology.neighborOnSide(postScr, "left", screens, 0);
        const postRight = ScreenTopology.neighborOnSide(postScr, "right", screens, 0);

        if (!postLeft && pet.x < postMinX) {
            pet.x = postMinX;
            pet.vx = Math.abs(pet.vx) * 0.9;
            if (pet.walkTargetActive && !pet.climbing && pet.walkTarget < postMinX)
                pet.walkTarget = postMinX;
        } else if (!postRight && pet.x > postMaxX) {
            pet.x = postMaxX;
            pet.vx = -Math.abs(pet.vx) * 0.9;
            if (pet.walkTargetActive && !pet.climbing && pet.walkTarget > postMaxX)
                pet.walkTarget = postMaxX;
        }

        if (pet.onGround) {
            if (postScr.name !== scr.name) {
                if (postFloorY > pet.y + 4) {
                    pet.onGround = false;
                    pet.vy = 0;
                } else if (postFloorY < pet.y - 4) {
                    pet.y = postFloorY;
                }
            } else if (Math.abs(pet.y - postFloorY) > 1) {
                pet.y = postFloorY;
            }
        }

        let justLanded = false;
        if (pet.y > postFloorY) {
            pet.y = postFloorY;
            if (Math.abs(pet.vy) > 3) {
                pet.vy = -Math.abs(pet.vy) * 0.5;
            } else {
                pet.vy = 0;
                if (!pet.walkTargetActive)
                    pet.vx = 0;
                if (!pet.onGround) {
                    pet.onGround = true;
                    pet.setAnim("land");
                    pet.landUntil = now + 500;
                    justLanded = true;
                }
            }
        } else if (pet.vy < 0 && pet.y < postCeilingY) {
            pet.y = postCeilingY;
            pet.vy = Math.abs(pet.vy) * 0.5;
        }

        return justLanded;
    }
}
