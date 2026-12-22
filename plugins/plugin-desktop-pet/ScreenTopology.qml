pragma ComponentBehavior: Bound

import QtQuick
import qs.services

// Multi-monitor spatial geometry registry and topology queries (adjacency, reachability, outer
// walls, and bar-aware bounds). Rebuilds its sorted cache only when monitors register/change so
// per-frame physics queries perform zero array allocations.
QtObject {
    id: root

    property var screenMap: ({})
    property var screens: []
    property int revision: 0

    signal screenRemoved(string name)

    function rebuildCache(): void {
        const list = [];
        for (const name in screenMap) {
            const s = screenMap[name];
            if (s && s.width > 0 && s.height > 0)
                list.push(s);
        }
        list.sort((a, b) => (a.x !== b.x ? a.x - b.x : a.y - b.y));
        screens = list;
    }

    function registerScreen(name: string, x: real, y: real, width: real, height: real, borderThickness: real, floorOffset: real, ceilingOffset: real, leftOffset: real, rightOffset: real, visible: bool): void {
        if (!name)
            return;
        const next = Object.assign({}, screenMap);
        next[name] = {
            name,
            x,
            y,
            width,
            height,
            borderThickness,
            floorOffset,
            ceilingOffset,
            leftOffset,
            rightOffset,
            visible
        };
        screenMap = next;
        rebuildCache();
        revision++;
    }

    function unregisterScreen(name: string): void {
        if (!name || !(name in screenMap))
            return;
        const next = Object.assign({}, screenMap);
        delete next[name];
        screenMap = next;
        rebuildCache();
        revision++;
        screenRemoved(name);
    }

    function clear(): void {
        screenMap = ({});
        screens = [];
        revision++;
    }

    function scopeFor(sharedMonitors: bool, homeScreen: string): var {
        if (!sharedMonitors && homeScreen !== "") {
            const s = screenMap[homeScreen];
            return s && s.width > 0 && s.height > 0 ? [s] : [];
        }
        return screens;
    }

    function focusedScreen(): var {
        if (screens.length === 0)
            return null;
        const focusedName = Hypr.focusedMonitor?.name ?? "";
        return screenMap[focusedName] ?? screens[0];
    }

    function floorY(scr: var, spriteSize: real): real {
        return scr.y + scr.height - spriteSize - scr.borderThickness - scr.floorOffset;
    }

    function ceilingY(scr: var): real {
        return scr.y + scr.ceilingOffset + scr.borderThickness;
    }

    function minX(scr: var): real {
        return scr.x + scr.leftOffset;
    }

    function maxX(scr: var, spriteSize: real): real {
        return scr.x + scr.width - spriteSize - scr.rightOffset;
    }

    function screenAt(cx: real, cy: real, list: var): var {
        if (!list || list.length === 0)
            return null;

        for (const s of list) {
            if (cx >= s.x && cx <= s.x + s.width && cy >= s.y && cy <= s.y + s.height)
                return s;
        }

        let best = list[0];
        let bestDist = Infinity;
        for (const s of list) {
            const dx = cx < s.x ? s.x - cx : (cx > s.x + s.width ? cx - (s.x + s.width) : 0);
            const dy = cy < s.y ? s.y - cy : (cy > s.y + s.height ? cy - (s.y + s.height) : 0);
            const dist = dx * dx + dy * dy;
            if (dist < bestDist) {
                bestDist = dist;
                best = s;
            }
        }
        return best;
    }

    function neighborOnSide(scr: var, side: string, list: var, maxCeilingDiff: real): var {
        if (!scr || !list || list.length < 2)
            return null;

        const edgeTolerance = 12;
        for (const other of list) {
            if (other.name === scr.name)
                continue;

            const touching = side === "left" ? Math.abs((other.x + other.width) - scr.x) <= edgeTolerance : Math.abs((scr.x + scr.width) - other.x) <= edgeTolerance;
            if (!touching)
                continue;

            const verticalOverlap = Math.min(scr.y + scr.height, other.y + other.height) - Math.max(scr.y, other.y);
            if (verticalOverlap <= 0)
                continue;

            if (maxCeilingDiff > 0 && Math.abs(ceilingY(other) - ceilingY(scr)) > maxCeilingDiff)
                continue;

            return other;
        }
        return null;
    }

    function horizontallyReachable(startScr: var, list: var): var {
        if (!startScr || !list || list.length === 0)
            return [];

        const visited = {};
        const queue = [startScr];
        const result = [];
        visited[startScr.name] = true;

        while (queue.length > 0) {
            const cur = queue.shift();
            result.push(cur);
            for (const side of ["left", "right"]) {
                const next = neighborOnSide(cur, side, list, 0);
                if (next && !visited[next.name]) {
                    visited[next.name] = true;
                    queue.push(next);
                }
            }
        }
        return result;
    }

    function outerWalls(list: var, spriteSize: real): var {
        const walls = [];
        for (const s of list) {
            if (!neighborOnSide(s, "left", list, 0))
                walls.push({
                    screen: s,
                    side: "left",
                    dir: -1,
                    x: minX(s)
                });
            if (!neighborOnSide(s, "right", list, 0))
                walls.push({
                    screen: s,
                    side: "right",
                    dir: 1,
                    x: maxX(s, spriteSize)
                });
        }
        return walls;
    }
}
