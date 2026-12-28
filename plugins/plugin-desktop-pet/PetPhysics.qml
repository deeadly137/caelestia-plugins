pragma ComponentBehavior: Bound

import QtQuick
import deeadly137.desktoppet

// Pure per-frame kinematics and collision stepper for pets, treats, and particles.
// Decoupled from collection lifecycle and high-level social AI (which live in PetWorld).
QtObject {
    id: root

    required property PetCatalog catalog
    required property ScreenTopology topology

    function stepParticle(p: var, dt: real, timeScale: real): var {
        const age = p.age + dt;
        if (age >= p.lifetime)
            return null;

        const worldX = p.worldX + p.vx * timeScale;
        const worldY = p.worldY + p.vy * timeScale;
        const vy = p.vy * Math.pow(0.97, timeScale);

        const t = age / p.lifetime;
        const itemOpacity = t < 0.2 ? t / 0.2 : Math.max(0, 1 - (t - 0.2) / 0.8);
        const itemScale = 0.85 + Math.sin(Math.min(1, t * 2) * Math.PI * 0.5) * 0.25;
        return {
            worldX,
            worldY,
            vy,
            itemOpacity,
            itemScale,
            age
        };
    }

    function stepTreat(t: var, dt: real, timeScale: real, scope: var, eaters: int, now: double): var {
        let worldY = t.worldY;
        let vy = t.vy;
        let onGround = t.onGround;
        const scr = topology.screenAt(t.worldX, worldY, scope);
        if (scr && !onGround) {
            vy += catalog.gravity * 0.75 * timeScale;
            worldY += vy * timeScale;
            const groundY = scr.y + scr.height - scr.borderThickness - scr.floorOffset - 22;
            if (worldY >= groundY) {
                worldY = groundY;
                if (Math.abs(vy) > 2.5) {
                    vy = -Math.abs(vy) * 0.4;
                } else {
                    vy = 0;
                    onGround = true;
                }
            }
        }

        let remainingSec = t.remainingSec;
        if (eaters > 0)
            remainingSec -= dt * (1 + (eaters - 1) * 0.45);

        if (!(remainingSec > 0 && (eaters > 0 || (now - t.createdAt) <= 30000)))
            return null;

        return {
            worldY,
            vy,
            onGround,
            remainingSec
        };
    }

    function clampDragPosition(worldX: real, worldY: real, screens: var, spriteSize: real): point {
        const scr = topology.screenAt(worldX + spriteSize / 2, worldY + spriteSize / 2, screens);
        if (!scr)
            return Qt.point(worldX, worldY);

        const hasLeft = topology.neighborOnSide(scr, "left", screens, 0) !== null;
        const hasRight = topology.neighborOnSide(scr, "right", screens, 0) !== null;

        let clampedX = worldX;
        if (!hasLeft)
            clampedX = Math.max(topology.minX(scr), clampedX);
        if (!hasRight)
            clampedX = Math.min(topology.maxX(scr, spriteSize), clampedX);

        const clampedY = Math.max(topology.ceilingY(scr), Math.min(topology.floorY(scr, spriteSize), worldY));
        return Qt.point(clampedX, clampedY);
    }

    function stepWallClimb(pet: PetAgent, timeScale: real, scr: var, screens: var, artScale: real, spriteSize: real): void {
        const minX = topology.minX(scr);
        const maxX = topology.maxX(scr, spriteSize);
        const ceilingY = topology.ceilingY(scr);

        pet.y += pet.vy * timeScale;
        pet.x = pet.climbDir < 0 ? minX - catalog.climbArtOffset * artScale : maxX + catalog.climbArtOffset * artScale;

        if (pet.y <= ceilingY) {
            pet.y = ceilingY - catalog.ceilingLift * artScale;
            pet.climbing = false;
            pet.ceilingWalk = true;

            let targetScr = scr;
            const aligned = topology.neighborOnSide(scr, pet.climbDir < 0 ? "right" : "left", screens, 48);
            if (aligned && Math.random() < 0.5)
                targetScr = aligned;

            const lo = topology.minX(targetScr) + 60;
            const hi = topology.maxX(targetScr, spriteSize) - 60;
            pet.walkTarget = hi > lo ? lo + Math.random() * (hi - lo) : (topology.minX(targetScr) + topology.maxX(targetScr, spriteSize)) / 2;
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

        pet.vx = Math.sign(dxc) * catalog.ceilingWalkSpeed;
        pet.facingRight = pet.vx > 0;
        let nextX = pet.x + pet.vx * timeScale;

        const minX = topology.minX(scr);
        const maxX = topology.maxX(scr, spriteSize);
        const ceilLeft = topology.neighborOnSide(scr, "left", screens, 48);
        const ceilRight = topology.neighborOnSide(scr, "right", screens, 48);
        if (!ceilLeft && nextX < minX) {
            nextX = minX;
            pet.walkTargetActive = false;
        } else if (!ceilRight && nextX > maxX) {
            nextX = maxX;
            pet.walkTargetActive = false;
        }

        pet.x = nextX;
        const nextScr = topology.screenAt(pet.x + spriteSize / 2, pet.y + spriteSize / 2, screens);
        if (nextScr)
            pet.y = topology.ceilingY(nextScr) - catalog.ceilingLift * artScale;
    }

    // Steps ground walking, airborne gravity, outer-wall bouncing, and bezel floor transitions.
    // Returns true if the pet just landed and is eligible for an immediate post-landing walk roll.
    function stepMotion(pet: PetAgent, timeScale: real, scr: var, screens: var, spriteSize: real, now: double): bool {
        const minX = topology.minX(scr);
        const maxX = topology.maxX(scr, spriteSize);
        const leftNeighbor = topology.neighborOnSide(scr, "left", screens, 0);
        const rightNeighbor = topology.neighborOnSide(scr, "right", screens, 0);

        if (!pet.onGround) {
            pet.vy += catalog.gravity * timeScale;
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
                    pet.vy = -catalog.climbSpeed;
                    pet.onGround = false;
                    pet.facingRight = pet.climbDir > 0;
                } else {
                    pet.setAnim(catalog.pickIdleAnim());
                }
            } else {
                const speed = (pet.targetTreatId >= 0 || pet.chaseTargetId >= 0) ? catalog.excitedWalkSpeed : catalog.walkSpeed;
                pet.vx = Math.sign(dx) * speed;
                pet.facingRight = pet.vx > 0;
                pet.setAnim("walk");
            }
        }

        pet.x += pet.vx * timeScale;
        pet.y += pet.vy * timeScale;

        const postScr = topology.screenAt(pet.x + spriteSize / 2, pet.y + spriteSize / 2, screens) ?? scr;
        const postMinX = topology.minX(postScr);
        const postMaxX = topology.maxX(postScr, spriteSize);
        const postFloorY = topology.floorY(postScr, spriteSize);
        const postCeilingY = topology.ceilingY(postScr);
        const postLeft = topology.neighborOnSide(postScr, "left", screens, 0);
        const postRight = topology.neighborOnSide(postScr, "right", screens, 0);

        if (!postLeft && pet.x < postMinX) {
            pet.x = postMinX;
            pet.vx = Math.abs(pet.vx) * 0.45;
            if (pet.walkTargetActive && !pet.climbing && pet.walkTarget < postMinX)
                pet.walkTarget = postMinX;
        } else if (!postRight && pet.x > postMaxX) {
            pet.x = postMaxX;
            pet.vx = -Math.abs(pet.vx) * 0.45;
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
            if (Math.abs(pet.vy) > 4.5) {
                pet.vy = -Math.abs(pet.vy) * 0.3;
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
            pet.vy = Math.abs(pet.vy) * 0.35;
        }

        return justLanded;
    }
}
