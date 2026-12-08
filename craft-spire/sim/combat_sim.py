"""
铸融工匠 · 第一章战斗数值模拟
目的：比较“直接打出 / 总是合成 / 自适应”在 V1（熔合1精力）与 V2（熔合2精力）下的表现。
简化：忽略 3x3 的具体摆位，只校验 2 连/3 连组合是否可成立；产物冷却用冷却槽表示。
"""

from dataclasses import dataclass, replace
import random
import statistics


@dataclass(frozen=True)
class Card:
    name: str
    cost: int
    kind: str  # attack / defense / material
    damage: int = 0
    block: int = 0
    draw: int = 0
    burn: int = 0
    weak: int = 0
    break_: int = 0
    tags: tuple = ()
    contribution: int = 0
    tendency: str = ""
    sturdy: int = 0
    pierce: bool = False
    counter: int = 0
    product: bool = False
    fused_bonus: int = 0


def C(**kw):
    return Card(**kw)


CARDS = {
    "剑劈砍": C(name="剑劈砍", cost=1, kind="attack", damage=6, tags=("锋",), contribution=6),
    "突刺": C(name="突刺", cost=1, kind="attack", damage=5, draw=1, tags=("锋",), contribution=5),
    "格挡": C(name="格挡", cost=1, kind="defense", block=6, tags=("硬",), contribution=6),
    "盾击": C(name="盾击", cost=1, kind="defense", block=5, damage=3, tags=("硬",), contribution=5),
    "木": C(name="木", cost=1, kind="material", damage=5, tags=("韧",), contribution=4, tendency="attack"),
    "石": C(name="石", cost=1, kind="material", block=5, tags=("硬",), contribution=4, tendency="defense"),
    "热油": C(name="热油", cost=1, kind="material", damage=4, tags=("油", "燃"), contribution=4, tendency="skill"),
    "火药": C(name="火药", cost=1, kind="material", damage=4, tags=("燃", "爆"), contribution=6, tendency="attack"),
    "皮革": C(name="皮革", cost=1, kind="material", block=6, tags=("韧",), contribution=4, tendency="defense"),
    "麻绳": C(name="麻绳", cost=1, kind="material", damage=3, weak=1, tags=("缠",), contribution=4, tendency="skill"),
    "铁片": C(name="铁片", cost=1, kind="material", damage=6, tags=("锋", "硬"), contribution=6, tendency="attack"),
    "重斩": C(name="重斩", cost=2, kind="attack", damage=14, tags=("锋", "硬"), contribution=14),
    "破甲刺": C(name="破甲刺", cost=1, kind="attack", damage=5, break_=1, tags=("锋",), contribution=5),
    "回风斩": C(name="回风斩", cost=1, kind="attack", damage=6, tags=("锋",), contribution=6, fused_bonus=4),
    "铁壁": C(name="铁壁", cost=2, kind="defense", block=14, tags=("硬", "韧"), contribution=14),
    "翻滚": C(name="翻滚", cost=1, kind="defense", block=5, draw=1, tags=("韧",), contribution=5),
    "反击": C(name="反击", cost=1, kind="defense", block=6, counter=3, tags=("硬", "锋"), contribution=6),
}

STARTER = ["剑劈砍", "剑劈砍", "突刺", "格挡", "格挡", "盾击", "木", "石", "热油", "火药"]
DECK_B = STARTER + ["皮革", "麻绳", "铁片"]

RECIPES = [
    {
        "name": "烈焰打击",
        "cards": ("剑劈砍", "热油"),
        "product": C(name="烈焰打击", cost=0, kind="attack", damage=12, burn=3, product=True),
    },
    {
        "name": "爆裂斩",
        "cards": ("剑劈砍", "火药"),
        "product": C(name="爆裂斩", cost=0, kind="attack", damage=12, product=True),
    },
    {
        "name": "剑盾一体",
        "cards": ("剑劈砍", "格挡"),
        "product": C(name="剑盾一体", cost=0, kind="attack", damage=6, block=3, break_=1, product=True),
    },
    {
        "name": "缚身刺",
        "cards": ("突刺", "麻绳"),
        "product": C(name="缚身刺", cost=0, kind="attack", damage=8, weak=1, product=True),
    },
    {
        "name": "铁木棒",
        "cards": ("木", "铁片"),
        "product": C(name="铁木棒", cost=0, kind="attack", damage=10, break_=1, product=True),
    },
    {
        "name": "石革甲",
        "cards": ("皮革", "石"),
        "product": C(name="石革甲", cost=0, kind="defense", block=10, sturdy=2, product=True),
    },
    {
        "name": "烟幕甲",
        "cards": ("皮革", "热油"),
        "product": C(name="烟幕甲", cost=0, kind="defense", block=9, weak=1, product=True),
    },
    {
        "name": "石壁撞击",
        "cards": ("盾击", "石"),
        "product": C(name="石壁撞击", cost=0, kind="defense", block=9, damage=5, product=True),
    },
    {
        "name": "爆烟",
        "cards": ("格挡", "火药"),
        "product": C(name="爆烟", cost=0, kind="defense", block=10, weak=1, product=True),
    },
    {
        "name": "烈焰长枪",
        "cards": ("剑劈砍", "热油", "木"),
        "product": C(name="烈焰长枪", cost=0, kind="attack", damage=16, burn=3, pierce=True, product=True),
    },
]


def direct_value(card: Card) -> float:
    return (
        card.damage
        + card.block * 0.9
        + card.draw * 3
        + card.weak * 3
        + card.break_ * 3
        + card.counter * 1.5
        + card.burn * 2
    )


def product_value(card: Card, enemy) -> float:
    value = (
        card.damage
        + card.block * 0.9
        + card.burn * 2
        + card.weak * 3
        + card.break_ * 3
        + card.counter * 1.5
        + card.sturdy * 1
    )
    if card.pierce:
        value += max(enemy.block, 0) * 0.8
    return value


def generic_product(base: Card, adds: tuple, enemy_block: int) -> Card:
    tags = set(base.tags)
    for add in adds:
        tags.update(add.tags)

    if base.kind == "attack" or (base.kind == "material" and base.tendency == "attack"):
        kind = "attack"
        damage = base.damage
        block = 0.0
        for add in adds:
            if add.kind == "attack":
                damage += add.damage
            elif add.kind == "defense":
                block += add.block * 0.5
            else:
                damage += add.contribution
    elif base.kind == "defense" or (base.kind == "material" and base.tendency == "defense"):
        kind = "defense"
        block = float(base.block)
        damage = 0.0
        for add in adds:
            if add.kind == "defense":
                block += add.block
            elif add.kind == "attack":
                damage += add.damage * 0.5
            else:
                block += add.contribution
    else:
        # 技倾向材料：按自身更擅长的一侧成件
        if base.damage >= base.block:
            kind = "attack"
            damage = float(base.damage)
            block = 0.0
            for add in adds:
                if add.kind == "attack":
                    damage += add.damage
                elif add.kind == "defense":
                    block += add.block * 0.5
                else:
                    damage += add.contribution
        else:
            kind = "defense"
            block = float(base.block)
            damage = 0.0
            for add in adds:
                if add.kind == "defense":
                    block += add.block
                elif add.kind == "attack":
                    damage += add.damage * 0.5
                else:
                    block += add.contribution

    burn = 0
    weak = 0
    break_ = 0
    pierce = False
    sturdy = 0

    if "油" in tags and "燃" in tags:
        if kind == "attack":
            damage += 2
            burn += 3
        else:
            block -= 1
            weak += 1
    if "锋" in tags and "硬" in tags:
        break_ += 1
    if "韧" in tags and "硬" in tags and kind == "defense":
        block += 2
    if "缠" in tags and "锋" in tags and kind == "attack":
        damage -= 1
        weak += 1
    if "燃" in tags and "爆" in tags:
        if kind == "attack":
            damage += 2
        else:
            block -= 2
            weak += 1
    if "硬" in tags and sum(1 for t in tags if t == "硬") >= 2 and kind == "defense":
        block += 2
    if len(adds) == 2:
        if kind == "attack":
            pierce = True
        else:
            block += 2

    return C(
        name="通用造物",
        cost=0,
        kind=kind,
        damage=max(0, int(damage)),
        block=max(0, int(block)),
        burn=burn,
        weak=weak,
        break_=break_,
        tags=tuple(sorted(tags)),
        product=True,
        pierce=pierce,
        sturdy=sturdy,
    )


def pick_indices(hand, names):
    used = set()
    out = []
    for name in names:
        found = None
        for i, card in enumerate(hand):
            if i in used or card.product:
                continue
            if card.name == name:
                found = i
                break
        if found is None:
            return None
        used.add(found)
        out.append(found)
    return tuple(out)


@dataclass
class Candidate:
    idxs: tuple
    product: Card
    named: bool
    fusion_cost: int
    pv: float
    iv: float
    net: float


def find_candidates(hand, enemy, fusion_cost):
    cands = []
    for recipe in RECIPES:
        idxs = pick_indices(hand, recipe["cards"])
        if idxs is None:
            continue
        product = replace(recipe["product"], product=True)
        pv = product_value(product, enemy)
        iv = sum(direct_value(hand[i]) for i in idxs)
        net = pv - iv - fusion_cost * 5 + 4
        cands.append(Candidate(idxs, product, True, fusion_cost, pv, iv, net))

    n = len(hand)
    for i in range(n):
        if hand[i].product:
            continue
        for j in range(i + 1, n):
            if hand[j].product:
                continue
            product = generic_product(hand[i], (hand[j],), enemy.block)
            if product.damage == 0 and product.block == 0:
                continue
            pv = product_value(product, enemy)
            iv = direct_value(hand[i]) + direct_value(hand[j])
            net = pv - iv - fusion_cost * 5 + 4
            cands.append(Candidate((i, j), product, False, fusion_cost, pv, iv, net))
    return cands


class Player:
    def __init__(self, deck_names=None):
        deck_names = deck_names or STARTER
        self.hp = 70
        self.block = 0
        self.energy = 3
        self.draw_pile = [CARDS[n] for n in deck_names]
        random.shuffle(self.draw_pile)
        self.hand = []
        self.discard = []
        self.exhaust = []
        self.cooling = []
        self.table = []
        self.counter = 0
        self.fused_this_turn = False

    def draw(self, n):
        for _ in range(n):
            if not self.draw_pile:
                if not self.discard:
                    return
                self.draw_pile = self.discard[:]
                self.discard.clear()
                random.shuffle(self.draw_pile)
            if len(self.hand) >= 10:
                return
            self.hand.append(self.draw_pile.pop())

    def start_turn(self):
        self.block = 0
        self.energy = 3
        self.counter = 0
        self.fused_this_turn = False
        for card in self.cooling:
            self.hand.append(replace(card, product=True))
        self.cooling.clear()
        self.draw(5)

    def end_turn(self):
        for card in self.hand:
            if card.product:
                self.exhaust.append(card)
            else:
                self.discard.append(card)
        self.hand.clear()


class Enemy:
    def __init__(self, name):
        self.name = name
        if name == "木桩卫兵":
            self.hp = 50
            self.intents = [("attack", 15), ("attack_block", 9, 5), ("attack", 17)]
        elif name == "锈甲卫":
            self.hp = 50
            self.intents = [("attack", 12), ("attack", 8), ("attack", 15), ("attack", 8)]
        else:
            self.hp = 40
            self.intents = [("steal",), ("attack", 11), ("steal",), ("attack", 11)]
        self.block = 0
        self.burn = 0
        self.weak = 0
        self.idx = 0
        self.force_attack = 0

    def start_player_turn(self, player, turn):
        if self.name == "锈甲卫":
            self.block = 6 if turn == 1 else 4
        if self.name == "窃料贼":
            if player.table:
                # 简化：偷走台面一张，暂不模拟台面囤积
                player.table.pop()
                self.force_attack = 0
            else:
                self.force_attack = 11

    def incoming(self):
        if self.name == "木桩卫兵":
            intent = self.intents[self.idx % len(self.intents)]
            atk = intent[1] if intent[0].startswith("attack") else 0
        elif self.name == "锈甲卫":
            intent = self.intents[self.idx % len(self.intents)]
            atk = intent[1]
        else:
            atk = self.force_attack
        return max(0, atk - 3 * self.weak)

    def action(self, player):
        self.block = 0
        if self.name == "窃料贼":
            if self.force_attack:
                self.attack(player, self.force_attack)
                self.force_attack = 0
            return

        intent = self.intents[self.idx % len(self.intents)]
        self.idx += 1
        if intent[0] == "attack":
            self.attack(player, intent[1])
        elif intent[0] == "attack_block":
            self.attack(player, intent[1])
            self.block += intent[2]
        elif intent[0] == "steal":
            if player.table:
                player.table.pop()
            else:
                self.attack(player, 8)

    def attack(self, player, amount):
        raw = max(0, amount - 3 * self.weak)
        if self.weak > 0:
            self.weak -= 1
        absorbed = min(player.block, raw)
        player.block -= absorbed
        player.hp -= raw - absorbed
        if player.counter:
            self.hp -= player.counter
            player.counter = 0


def deal_damage(enemy, amount, pierce=False):
    if amount <= 0:
        return
    if pierce:
        enemy.hp -= amount
    else:
        absorbed = min(enemy.block, amount)
        enemy.block -= absorbed
        enemy.hp -= amount - absorbed


def play_card(player, enemy, card, stats):
    if card.product and card.product:
        # 冷却槽已经保证产物下回合才入手；此处只处理手牌里的产物
        pass
    if player.energy < card.cost:
        return False
    if card not in player.hand:
        return False
    player.hand.remove(card)
    player.energy -= card.cost
    damage = card.damage
    if card.fused_bonus and player.fused_this_turn:
        damage += card.fused_bonus
    if damage:
        deal_damage(enemy, damage, card.pierce)
        stats["damage_dealt"] += damage
    if card.block:
        player.block += card.block + card.sturdy
    if card.draw:
        player.draw(card.draw)
    if card.burn:
        enemy.burn += card.burn
    if card.weak:
        enemy.weak += card.weak
    if card.break_:
        enemy.block = max(0, enemy.block - 3 * card.break_)
    if card.counter:
        player.counter += card.counter
    if card.product:
        player.exhaust.append(card)
    else:
        player.discard.append(card)
    return True


def choose_craft(player, enemy, strategy, fusion_cost):
    candidates = find_candidates(player.hand, enemy, fusion_cost)
    if not candidates or strategy == "direct":
        return None

    if strategy == "craft":
        return max(candidates, key=lambda c: c.pv)

    if strategy == "chase":
        named = [c for c in candidates if c.named]
        return max(named, key=lambda c: c.pv) if named else None

    if strategy == "adaptive":
        incoming = enemy.incoming()
        if incoming >= player.hp:
            return None
        best = max(
            candidates,
            key=lambda c: c.net
            + (4 if enemy.block >= 4 and (c.product.break_ > 0 or c.product.pierce) else 0),
        )
        return best if best.net > 0 else None

    return None


def play_direct(player, enemy, stats):
    incoming = enemy.incoming()

    # 先打出手牌中的产物（0 费）
    for card in list(player.hand):
        if card.product:
            play_card(player, enemy, card, stats)
            if enemy.hp <= 0:
                return

    # 抽牌优先
    while True:
        draw_card = next((c for c in player.hand if c.draw and not c.product and c.cost <= player.energy), None)
        if not draw_card:
            break
        play_card(player, enemy, draw_card, stats)
        if enemy.hp <= 0:
            return

    # 防守到能挡住本回合伤害
    while player.block < incoming:
        block_card = max(
            (c for c in player.hand if not c.product and c.block and c.cost <= player.energy),
            key=lambda c: (c.block + c.counter * 2) / max(1, c.cost),
            default=None,
        )
        if not block_card:
            break
        play_card(player, enemy, block_card, stats)
        if enemy.hp <= 0:
            return

    # 攻击
    while True:
        attack_card = max(
            (
                c
                for c in player.hand
                if not c.product
                and (c.damage or c.break_ or c.burn or c.weak)
                and c.cost <= player.energy
            ),
            key=lambda c: (c.damage + c.break_ * 3 + c.burn * 2 + c.weak * 3) / max(1, c.cost),
            default=None,
        )
        if not attack_card:
            break
        play_card(player, enemy, attack_card, stats)
        if enemy.hp <= 0:
            return

    # 剩余牌
    for card in list(player.hand):
        if card.cost <= player.energy and not card.product:
            play_card(player, enemy, card, stats)
            if enemy.hp <= 0:
                return


def simulate(enemy_name, strategy, fusion_cost, deck_names=None):
    player = Player(deck_names)
    enemy = Enemy(enemy_name)
    stats = {
        "turns": 0,
        "craft_count": 0,
        "craft_available": 0,
        "named_available": 0,
        "no_route": 0,
        "dead_turns": 0,
        "damage_dealt": 0,
    }

    for turn in range(1, 31):
        stats["turns"] = turn
        player.start_turn()
        enemy.start_player_turn(player, turn)
        if player.hp <= 0:
            break
        if enemy.hp <= 0:
            break

        candidates = find_candidates(player.hand, enemy, fusion_cost)
        if candidates:
            stats["craft_available"] += 1
        else:
            stats["no_route"] += 1
        if any(c.named for c in candidates):
            stats["named_available"] += 1
        if not candidates and not any(c.cost <= player.energy for c in player.hand):
            stats["dead_turns"] += 1

        candidate = choose_craft(player, enemy, strategy, fusion_cost)
        if candidate and player.energy >= fusion_cost:
            for idx in sorted(candidate.idxs, reverse=True):
                player.hand.pop(idx)
            player.energy -= fusion_cost
            player.cooling.append(replace(candidate.product, product=True))
            player.fused_this_turn = True
            stats["craft_count"] += 1

        play_direct(player, enemy, stats)
        if enemy.hp <= 0:
            break

        if enemy.burn > 0:
            enemy.hp -= enemy.burn
            enemy.burn -= 1
        if enemy.hp <= 0:
            break

        player.end_turn()
        enemy.action(player)
        if player.hp <= 0 or enemy.hp <= 0:
            break

    return {
        "win": 1 if enemy.hp <= 0 and player.hp > 0 else 0,
        "turns": stats["turns"],
        "hp": max(0, player.hp),
        "damage_taken": 70 - max(0, player.hp),
        "craft": stats["craft_count"],
        "craft_available": stats["craft_available"],
        "named_available": stats["named_available"],
        "no_route": stats["no_route"],
        "dead_turns": stats["dead_turns"],
        "damage_dealt": stats["damage_dealt"],
    }


def run(enemy_name, strategy, fusion_cost, trials=3000, deck_names=None):
    random.seed(20261127)
    rows = [simulate(enemy_name, strategy, fusion_cost, deck_names) for _ in range(trials)]
    turns = [r["turns"] for r in rows]
    return {
        "enemy": enemy_name,
        "strategy": strategy,
        "fusion": fusion_cost,
        "trials": trials,
        "win": sum(r["win"] for r in rows) / trials,
        "turns": statistics.mean(turns),
        "hp": statistics.mean(r["hp"] for r in rows),
        "craft": statistics.mean(r["craft"] for r in rows),
        "named": statistics.mean(r["named_available"] / max(1, r["turns"]) for r in rows),
        "available": statistics.mean(r["craft_available"] / max(1, r["turns"]) for r in rows),
        "no_route": statistics.mean(r["no_route"] / max(1, r["turns"]) for r in rows),
        "dead": statistics.mean(r["dead_turns"] / max(1, r["turns"]) for r in rows),
    }


if __name__ == "__main__":
    enemies = ["木桩卫兵", "锈甲卫", "窃料贼"]
    strategies = ["direct", "craft", "chase", "adaptive"]
    print("enemy,strategy,fusion,trials,win,turns,hp,craft,named_avail,craft_avail,no_route,dead_turn")
    for enemy in enemies:
        deck = DECK_B if enemy == "锈甲卫" else STARTER
        for strategy in strategies:
            for fusion in (1, 2):
                r = run(enemy, strategy, fusion, trials=2000, deck_names=deck)
                print(
                    f"{r['enemy']},{r['strategy']},{r['fusion']},{r['trials']},"
                    f"{r['win']:.3f},{r['turns']:.2f},{r['hp']:.1f},{r['craft']:.2f},"
                    f"{r['named']:.2f},{r['available']:.2f},{r['no_route']:.2f},{r['dead']:.2f}"
                )
