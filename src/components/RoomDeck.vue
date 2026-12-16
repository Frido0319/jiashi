<script setup>
import { ref, computed, watch, onBeforeUnmount, nextTick } from "vue";
const props = defineProps(["room", "host", "shop", "media", "frame", "busy"]);
const emit = defineEmits(["vote", "finish", "detail"]);
const labels = ["排除", "不太想", "可以", "想吃"],
  marks = ["×", "←", "✓", "♥"];
const grade = {
  excluded: "已排除",
  over: "超预算",
  unknown: "待核价",
  ok: "全员接受",
  retry: "需再确认",
};
const choices = ref({ ...props.room.choices }),
  budget = ref(props.room.budget ?? ""),
  history = ref([]);
const current = ref(props.room.voted ? null : props.room.ids[0]);
const ids = computed(() => props.room.ids),
  active = computed(() =>
    current.value == null ? null : props.shop(current.value),
  );
const peek = computed(() => {
  const id = ids.value.find(
    (x) => x !== current.value && choices.value[x] == null,
  );
  return id ? props.shop(id) : null;
});
const count = computed(
  () => ids.value.filter((id) => choices.value[id] != null).length,
);
const pending = computed(() =>
  ids.value.find((id) => choices.value[id] == null),
);
const dirty = computed(
  () =>
    !props.room.voted ||
    Number(budget.value) !== Number(props.room.budget) ||
    ids.value.some((id) => choices.value[id] !== props.room.choices?.[id]),
);
const winner = computed(() =>
  props.room.outcome?.find((v) => v.grade === "ok"),
);
const matched = computed(
  () => props.room.outcome?.filter((v) => v.grade === "ok") || [],
);
const feature = computed(() => winner.value && props.shop(winner.value.id));
const priority = { ok: 0, retry: 1, unknown: 2, over: 3, excluded: 4 };
const deck = ref(null);
const outcome = computed(() =>
  [...(props.room.outcome || [])].sort(
    (a, b) => priority[a.grade] - priority[b.grade],
  ),
);
const celebrate = ref(false);
watch(
  () => props.room.phase,
  (phase, prev) => {
    if (phase === "done" && prev === "voting") {
      const box = deck.value?.getBoundingClientRect();
      if (box && box.bottom > 0 && box.top < window.innerHeight) {
        celebrate.value = !!winner.value;
        nextTick(() => {
          const el = deck.value;
          if (!el) return;
          const pos = el.getBoundingClientRect();
          if (pos.top < 0 || pos.top + 300 > window.innerHeight)
            el.scrollIntoView({ block: "center", behavior: "instant" });
        });
      }
      stop();
    }
  },
);
const card = ref(null),
  moving = ref(false),
  dx = ref(0),
  animating = ref(false);
let gesture = null,
  flight = null;
function stop() {
  gesture = null;
  flight?.cancel();
  flight = null;
  moving.value = false;
  dx.value = 0;
  animating.value = false;
}
onBeforeUnmount(stop);
function start(e) {
  if (!e.isPrimary || e.button !== 0 || animating.value || props.busy) return;
  gesture = { id: e.pointerId, x: e.clientX, y: e.clientY };
  e.currentTarget.setPointerCapture(e.pointerId);
}
function move(e) {
  if (!gesture || gesture.id !== e.pointerId) return;
  const x = e.clientX - gesture.x,
    y = e.clientY - gesture.y;
  if (!moving.value && Math.abs(y) > 9 && Math.abs(y) > Math.abs(x)) {
    stop();
    return;
  }
  if (!moving.value && Math.abs(x) < 6) return;
  moving.value = true;
  dx.value = x;
}
function release(e) {
  if (!gesture || gesture.id !== e.pointerId) return;
  move(e);
  if (!gesture) return;
  const threshold = Math.min(95, card.value.clientWidth * 0.23);
  gesture = null;
  moving.value = false;
  if (Math.abs(dx.value) >= threshold) choose(dx.value > 0 ? 3 : 1);
  else dx.value = 0;
}
function cancel() {
  if (gesture) stop();
}
async function choose(j) {
  if (
    animating.value ||
    props.busy ||
    !active.value ||
    props.room.phase !== "voting"
  )
    return;
  const id = current.value,
    sign = j >= 2 ? 1 : -1;
  animating.value = true;
  gesture = null;
  moving.value = false;
  if (
    !matchMedia("(prefers-reduced-motion: reduce)").matches &&
    card.value?.animate
  ) {
    const start = dx.value,
      end = sign * (card.value.offsetWidth + 65);
    flight = card.value.animate(
      [
        {
          transform:
            "translateX(" + start + "px) rotate(" + start / 24 + "deg)",
          opacity: 1,
        },
        {
          transform:
            "translate(" + end + "px,-24px) rotate(" + sign * 14 + "deg)",
          opacity: 0,
        },
      ],
      { duration: 245, easing: "cubic-bezier(.4,0,.8,.45)", fill: "forwards" },
    );
    try {
      await flight.finished;
    } catch {
      return;
    }
  }
  history.value.push({ id, old: choices.value[id] });
  choices.value[id] = j;
  current.value = pending.value ?? null;
  stop();
}
function undo() {
  if (animating.value || !history.value.length) return;
  const { id, old } = history.value.pop();
  if (old == null) delete choices.value[id];
  else choices.value[id] = old;
  current.value = id;
}
function submit() {
  if (pending.value != null || props.busy || animating.value) return;
  emit("vote", {
    code: props.room.code,
    choices: { ...choices.value },
    budget: budget.value || null,
  });
}
</script>
<template>
  <div ref="deck" class="deck" :class="{ celebrate }">
    <div v-if="room.phase === 'voting'" class="play">
      <div class="stage">
        <div class="row">
          <strong>{{ active ? "这家怎么样？" : "我的选择" }}</strong
          ><button
            class="undo"
            aria-label="撤销"
            :disabled="!history.length || animating || busy"
            @click="undo"
          >
            ↶ 撤销</button
          ><small aria-live="polite">已选 {{ count }} / {{ ids.length }}</small>
        </div>
        <div class="track">
          <i
            v-for="id in ids"
            :key="id"
            :class="{ marked: choices[id] != null, now: id === current }"
          ></i>
        </div>
        <div v-if="active" class="stack">
          <div class="under" aria-hidden="true">
            <template v-if="peek"
              ><div class="tile" v-if="media(peek)">
                <img
                  :src="'/local-cover/' + peek.id"
                  :style="frame(peek, 0)"
                  alt=""
                />
              </div>
              <small>下一家</small><strong>{{ peek.name }}</strong></template
            >
            <template v-else><strong>✓ 确认我的选择</strong></template>
          </div>
          <div
            class="swipeCard"
            :key="current"
            ref="card"
            :class="{ moving }"
            :style="{
              transform: 'translateX(' + dx + 'px) rotate(' + dx / 24 + 'deg)',
            }"
            @pointerdown="start"
            @pointermove="move"
            @pointerup="release"
            @pointercancel="cancel"
            @lostpointercapture="cancel"
          >
            <div
              v-if="media(active)"
              class="mosaic"
              :class="{ single: !media(active)[2].length }"
            >
              <div
                v-for="j in media(active)[2].length || 1"
                :key="j"
                class="tile"
              >
                <img
                  draggable="false"
                  :src="'/local-cover/' + active.id"
                  :alt="active.dishes[j - 1] || active.name"
                  :style="frame(active, j - 1)"
                /><span>{{
                  media(active)[2].length ? active.dishes[j - 1] : active.kind
                }}</span>
              </div>
            </div>
            <div class="cardText">
              <div class="row">
                <small>{{ active.area }} · {{ active.kind }}</small
                ><b>{{
                  active.price ? "¥" + active.price + " / 人" : "人均待核"
                }}</b>
              </div>
              <h3>{{ active.name }}</h3>
              <p>
                {{
                  media(active)?.[2].length
                    ? active.addr
                    : active.dishes.join(" · ") || active.addr || "菜品待补充"
                }}
              </p>
            </div>
            <strong
              v-if="Math.abs(dx) > 12"
              class="stamp"
              :class="{ no: dx < 0 }"
              :style="{ opacity: Math.min(1, Math.abs(dx) / 70) }"
              >{{ dx > 0 ? "想吃" : "不太想" }}</strong
            >
          </div>
        </div>
        <div v-if="active" class="controls">
          <button
            v-for="(text, j) in labels"
            :aria-label="text"
            :key="text"
            :disabled="animating || busy"
            :aria-pressed="choices[current] === j"
            @click="choose(j)"
          >
            <b aria-hidden="true">{{ marks[j] }}</b
            >{{ text }}
          </button>
        </div>
        <p v-if="active" class="guide">左滑不太想 · 右滑想吃 · 点按钮也能选</p>
        <div v-else class="review" aria-live="polite">
          <b>{{ dirty ? "选好了，确认一下" : "已提交，等待公布" }}</b>
          <button v-for="id in ids" :key="id" @click="current = id">
            <span>{{ shop(id).name }}</span
            ><strong>{{ labels[choices[id]] }} ›</strong>
          </button>
          <small>点餐厅可修改，重新提交后生效。</small>
        </div>
      </div>
      <form class="jia-vote-panel" @submit.prevent="submit">
        <label
          >我的人均上限（元）<input
            v-model="budget"
            type="number"
            min="0.01"
            max="999999.99"
            step="0.01"
            placeholder="不限预算"
        /></label>
        <p>按全组最低上限筛选。任何人选了「排除」的店都不会入选。</p>
        <button
          class="primary"
          :disabled="count !== ids.length || !dirty || animating || busy"
        >
          {{ room.voted ? "更新投票" : "提交投票" }}
        </button>
        <div class="row">
          <strong>投票进度</strong
          ><small
            >{{ room.members.filter((m) => m.voted).length }} /
            {{ room.members.length }} 人</small
          >
        </div>
        <div v-for="(m, j) in room.members" :key="j" class="row member">
          <span>{{ m.name }}</span
          ><small>{{ m.voted ? "✓ 已提交" : "选择中" }}</small>
        </div>
        <button
          type="button"
          class="dark"
          v-if="host"
          :disabled="dirty || busy || !room.members.every((m) => m.voted)"
          @click="emit('finish')"
        >
          结束并公布
        </button>
        <small v-if="host">全员提交后即可公布结果</small>
      </form>
    </div>
    <div v-else-if="room.phase === 'done'" class="outcome" aria-live="polite">
      <div v-if="winner" class="success">
        <div v-if="celebrate" class="burst" aria-hidden="true">
          <i
            v-for="n in 24"
            :key="n"
            :style="{
              '--a': n * 137.5 + 'deg',
              '--r': 105 + (n % 6) * 29 + 'px',
              '--delay': (n % 5) * 39 + 'ms',
            }"
          ></i>
        </div>
        <svg class="seal" viewBox="0 0 60 60" aria-hidden="true">
          <circle cx="30" cy="30" r="28" fill="#1f684e" />
          <path
            d="M16 31l9 9 19-21"
            stroke="white"
            fill="none"
            stroke-width="5"
            stroke-linecap="round"
            stroke-linejoin="round"
          />
        </svg>
        <h2>匹配成功！</h2>
        <p>大家都能接受的餐厅有 {{ matched.length }} 家</p>
        <button class="starShop" @click="emit('detail', winner.id)">
          <div v-if="media(feature)" class="tile">
            <img
              :src="'/local-cover/' + winner.id"
              :style="frame(feature, 0)"
              :alt="feature.dishes[0] || winner.name"
            />
          </div>
          <div>
            <b>{{ winner.name }}</b
            ><small
              >{{ winner.yeses }} 人想吃 ·
              {{ room.members.length - winner.yeses }} 人可以</small
            >
          </div>
        </button>
      </div>
      <h3 v-else>
        {{
          outcome.some((v) => v.grade === "retry")
            ? "还差一点共识，看看备选"
            : "没有合适的店，换一组试试"
        }}
      </h3>
      <div class="rank" v-for="v in outcome" :key="v.id">
        <button @click="emit('detail', v.id)">{{ v.name }} ↗</button
        ><small
          >{{ grade[v.grade] }} · {{ v.price ? "¥" + v.price : "价格待核"
          }}{{
            ["ok", "retry"].includes(v.grade) ? " · " + v.yeses + " 人想吃" : ""
          }}</small
        >
      </div>
      <small>按结算时参考价筛选，备选需重新确认。</small>
    </div>
  </div>
</template>
<style scoped>
.deck {
  margin: 12px 0;
  --pine: #176447;
  --tang: #c64c21;
}
.play {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(250px, 32%);
  gap: 22px;
  align-items: start;
}
.stage,
.jia-vote-panel,
.success {
  border-radius: 20px;
  padding: 20px;
  background: #f9f5eb;
  min-width: 0;
  overflow: hidden;
}
.stage {
  background: radial-gradient(ellipse at top left, #fff2ce, transparent 70%),
    #f7ead9;
}
.deck .undo {
  margin-left: auto;
  border: 0;
  background: none;
  padding: 5px;
  color: #9b451e;
}
.track {
  display: flex;
  gap: 5px;
  margin: 12px 0 15px;
}
.track i {
  flex: 1;
  background: #dfd6c6;
  height: 5px;
  border-radius: 10px;
}
.track .marked {
  background: var(--pine);
}
.track .now {
  background: var(--tang);
}
.stack {
  isolation: isolate;
  position: relative;
  margin: 0 auto 21px;
  max-width: 525px;
}
.stack:before,
.stack:after {
  content: "";
  position: absolute;
  inset: 0 10px -7px;
  border-radius: 18px;
  background: #fffaf3;
  box-shadow: 0 4px 8px #8644161a;
  z-index: -1;
}
.stack:after {
  inset: 0 22px -13px;
  background: #fff6e4;
  z-index: -2;
}
.under {
  position: absolute;
  inset: 4px 9px 0;
  overflow: hidden;
  border-radius: 16px;
  background: #fffdfa;
  display: grid;
  align-content: center;
  gap: 8px;
  text-align: center;
  color: #73562d;
}
.under .tile {
  width: 100%;
  aspect-ratio: 2.15;
  height: auto;
}
.under strong {
  padding: 0 10px 10px;
}
.swipeCard {
  background: white;
  border-radius: 18px;
  position: relative;
  overflow: hidden;
  box-shadow: 0 5px 16px #682d1112;
  touch-action: pan-y;
  cursor: grab;
  user-select: none;
  -webkit-user-select: none;
  transition: transform 0.32s cubic-bezier(0.22, 1.5, 0.42, 1);
  animation: deal 0.34s cubic-bezier(0.2, 0.9, 0.35, 1.22);
}
.swipeCard.moving {
  cursor: grabbing;
  transition: none;
  animation: none;
}
.mosaic {
  display: grid;
  grid-template-columns: 1.86fr 1fr;
  grid-template-rows: 1fr 1fr;
  gap: 4px;
  aspect-ratio: 3.22;
}
.mosaic.single {
  display: block;
  aspect-ratio: 2.55;
}
.tile {
  position: relative;
  overflow: hidden;
  min-width: 0;
  min-height: 0;
  background: #e8dfcd;
  height: 100%;
}
.tile:first-child {
  grid-row: span 2;
}
.tile img {
  position: absolute;
  top: 0;
  left: 0;
  height: auto;
  max-width: none !important;
  pointer-events: none;
}
.tile span {
  position: absolute;
  inset: auto 0 0;
  color: white;
  text-shadow: 0 1px 4px #291605;
  background: linear-gradient(transparent, #261200bd);
  padding: 19px 9px 7px;
  font-size: 13px;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.tile:first-child span {
  font-size: 16px;
  padding: 28px 14px 10px;
}
.cardText {
  padding: 16px 19px;
}
.cardText b {
  color: var(--tang);
  white-space: nowrap;
}
.deck .cardText h3 {
  font-size: 21px;
  line-height: 1.4;
  margin: 10px 0 4px;
  cursor: inherit;
}
.deck .cardText p,
.deck .guide {
  margin: 0;
  font-size: 13px;
}
.stamp {
  position: absolute;
  top: 18px;
  left: 18px;
  transform: rotate(-9deg);
  padding: 6px 14px;
  background: #e0ffed;
  color: var(--pine);
  font-size: 25px;
  border: 3px solid;
  border-radius: 10px;
}
.stamp.no {
  left: auto;
  right: 18px;
  transform: rotate(9deg);
  background: #fff1cf;
  color: #a74022;
}
.controls {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 9px;
  margin: 0 auto;
  max-width: 525px;
}
.deck .controls button {
  border: 0;
  box-shadow: 0 3px 6px #6130090a;
  padding: 10px 0;
  transition: transform 0.16s;
}
.controls button b {
  display: block;
  font-size: 22px;
  line-height: 1.1;
  margin-bottom: 5px;
}
.controls button:nth-child(2) {
  color: #9a521d;
}
.controls button:nth-child(3) {
  color: var(--pine);
}
.deck .controls button:last-child {
  background: var(--tang);
  color: #fff;
}
.controls button[aria-pressed="true"] {
  outline: 2px solid #753c1e;
  outline-offset: 2px;
}
.controls button:active {
  transform: scale(0.94);
}
.deck .guide {
  margin-top: 14px;
  text-align: center;
}
.deck .jia-vote-panel {
  background: #f7f8f2;
}
.deck .jia-vote-panel label {
  margin-top: 0;
  font-weight: 650;
}
.deck .jia-vote-panel input {
  margin-top: 9px;
}
.jia-vote-panel > button {
  width: 100%;
  margin: 8px 0 18px;
}
.deck .jia-vote-panel p {
  font-size: 13px;
}
.jia-vote-panel .member {
  margin: 9px 0;
}
.member small {
  color: var(--pine);
}
.review {
  display: grid;
  gap: 9px;
  animation: deal 0.32s ease-out;
}
.review > b {
  font-size: 20px;
  margin-bottom: 7px;
}
.review button,
.rank {
  display: flex;
  justify-content: space-between;
  gap: 9px;
  align-items: center;
  text-align: left;
}
.review strong {
  white-space: nowrap;
  color: var(--tang);
}
.success {
  text-align: center;
  position: relative;
  background: radial-gradient(ellipse at top, #fff8d3, #e1f3de);
  padding: 26px 12px;
}
.seal {
  width: 56px;
  height: 56px;
}
.deck .success h2 {
  font-size: 28px;
  color: #18593c;
  margin: 5px 0;
}
.deck .success p {
  margin: 0 0 16px;
}
.deck .starShop {
  min-width: 0;
  display: inline-flex;
  align-items: center;
  gap: 14px;
  padding: 8px 16px 8px 8px;
  text-align: left;
  border: 0;
  box-shadow: 0 6px 16px #19452215;
}
.starShop .tile {
  width: 124px;
  aspect-ratio: 2.1;
  border-radius: 9px;
  flex-shrink: 0;
}
.starShop small {
  display: block;
  margin-top: 5px;
}
.rank {
  padding: 10px 0;
  border-bottom: 1px solid #ece8dd;
  margin-bottom: 8px;
}
.rank button {
  border: none;
  text-align: left;
  padding-left: 0;
}
.rank small {
  flex-shrink: 0;
}
.burst {
  position: absolute;
  inset: 0;
  pointer-events: none;
  overflow: hidden;
}
.burst i {
  position: absolute;
  top: 29%;
  left: 50%;
  background: #d78427;
  width: 6px;
  height: 12px;
  border-radius: 2px;
  opacity: 0;
  animation: spark 1.08s var(--delay) cubic-bezier(0.17, 0.71, 0.45, 1) both;
}
.burst i:nth-child(3n) {
  background: #338966;
  border-radius: 50%;
}
.burst i:nth-child(3n + 1) {
  background: #ed6842;
}
.celebrate .seal {
  animation: pop 0.56s cubic-bezier(0.23, 1.65, 0.44, 1) both;
}
.celebrate .seal path {
  stroke-dasharray: 45;
  animation: tick 0.34s 0.24s ease-out both;
}
.celebrate .success h2,
.celebrate .success p,
.celebrate .starShop {
  animation: deal 0.44s 0.28s both;
}
.celebrate .starShop {
  animation-delay: 0.48s;
}
@keyframes tick {
  from {
    stroke-dashoffset: 45;
  }
  to {
    stroke-dashoffset: 0;
  }
}
@keyframes spark {
  0% {
    opacity: 0;
    transform: translateY(0) rotate(var(--a)) translateX(16px);
  }
  16% {
    opacity: 1;
  }
  100% {
    opacity: 0;
    transform: translateY(92px) rotate(var(--a)) translateX(var(--r))
      rotate(300deg);
  }
}
@keyframes pop {
  from {
    opacity: 0;
    transform: scale(0.3) rotate(-20deg);
  }
  to {
    opacity: 1;
    transform: none;
  }
}
@keyframes deal {
  from {
    opacity: 0.1;
    transform: translateY(18px) scale(0.94);
  }
  to {
    opacity: 1;
    transform: none;
  }
}
@media (max-width: 760px) {
  .play {
    grid-template-columns: 1fr;
    gap: 12px;
  }
  .stage,
  .jia-vote-panel {
    padding: 12px;
  }
  .controls {
    gap: 5px;
  }
  .deck .controls button {
    font-size: 13px;
  }
  .deck .cardText h3 {
    font-size: 17px;
  }
  .cardText {
    padding: 12px;
  }
  .tile span {
    font-size: 11px;
    padding: 10px 5px 3px;
  }
  .tile:first-child span {
    font-size: 13px;
  }
  .rank {
    align-items: start;
    flex-direction: column;
    gap: 2px;
  }
  .starShop .tile {
    width: 88px;
  }
  .jia-vote-panel > button {
    margin-bottom: 10px;
  }
  .deck .guide {
    font-size: 12px;
  }
}
@media (prefers-reduced-motion: reduce) {
  .deck * {
    animation: none !important;
    transition: none !important;
  }
  .burst {
    display: none;
  }
}
</style>
