<template>
  <section class="live-round">
    <div v-if="r.phase === 'ready'" class="lobby">
      <small>邀请朋友输入房间号</small>
      <strong>{{ r.code }}</strong>
      <button @click="$emit('copy', r.code)">复制房间号</button>
      <p>
        {{ r.members.map((m) => m.name).join("、") }} ·
        {{ r.members.length }} 人已加入
      </p>
      <button
        v-if="host"
        class="primary"
        :disabled="busy || r.members.length < 2"
        @click="act('start')"
      >
        {{ r.members.length < 2 ? "等待朋友加入" : "开始选餐" }}
      </button>
      <p v-else>等待房主开始选餐</p>
      <small>开始后不能再加入。每轮匿名投票，全员想吃就定这家。</small>
    </div>
    <p v-else-if="r.phase === 'cancelled'">房间已取消</p>
    <div v-else-if="r.done && !winner" class="lobby">
      <h3>这轮没有全票通过的店</h3>
      <button v-if="host" :disabled="busy" @click="act('again')">
        再来一轮
      </button>
      <p v-else>等房主重新开局，或创建新房间。</p>
    </div>
    <div v-else class="draw" :key="r.turn">
      <button
        class="dishes"
        @click="$emit('detail', s.id)"
        :disabled="!s.id"
        aria-label="查看本轮餐厅详情"
      >
        <img v-if="s.cover" class="cover" :src="s.cover" alt="" />
        <template v-else-if="media(s) && !failed">
          <span v-for="i in media(s)[2].length === 3 ? 3 : 1" :key="i">
            <div class="crop">
              <img
                :src="'/local-cover/' + s.id"
                :style="frame(s, i - 1)"
                :alt="s.dishes?.[i - 1] || s.name"
                @error="failed = true"
              />
            </div>
          </span>
        </template>
        <b v-else>{{ s.kind || "一起吃" }}</b>
      </button>
      <div class="decision">
        <small v-if="winner">全票通过 · {{ r.members.length }} 人都想吃</small>
        <small v-else
          >随机选餐　{{ r.position }} / {{ r.total }}　·　不重复</small
        >
        <h2 v-if="winner">就吃这家！</h2>
        <h3>{{ winner?.name || s.name }}</h3>
        <p>
          {{ s.kind }}　{{
            (winner || s).price ? "人均 ¥" + (winner || s).price : "人均待核"
          }}
        </p>
        <p>{{ s.dishes?.join(" · ") }}</p>
        <template v-if="!r.done">
          <div class="meter">
            <i
              :style="{ width: (100 * r.submitted) / r.members.length + '%' }"
            ></i>
          </div>
          <p aria-live="polite">
            匿名投票　{{ r.submitted }} / {{ r.members.length }} 已提交
          </p>
          <div v-if="!r.voted" class="options">
            <button :disabled="busy" @click="cast(false)">换一家</button>
            <button :disabled="busy" class="primary" @click="cast(true)">
              想吃
            </button>
          </div>
          <p v-else>已投票，等待其他人…</p>
          <small>全员投完后揭晓，未全票通过自动换店。</small>
        </template>
        <button v-else-if="s.id" @click="$emit('detail', s.id)">
          查看餐厅详情
        </button>
      </div>
    </div>
    <div v-if="celebrate" class="fireworks" aria-hidden="true">
      <span v-for="k in 3" :key="k"
        ><i
          v-for="i in 18"
          :key="i"
          :style="{
            '--angle': i * 20 + 'deg',
            '--delay': k * 0.23 + 's',
            '--dist': (i % 2 ? 75 : 56) + 'px',
          }"
        ></i
      ></span>
    </div>
  </section>
</template>
<script>
export default {
  props: ["r", "host", "shop", "media", "frame", "busy"],
  emits: ["copy", "action", "detail"],
  data: () => ({ celebrate: false, failed: false }),
  computed: {
    winner() {
      return this.r.outcome?.[0];
    },
    s() {
      return this.shop(this.winner?.id || this.r.current);
    },
  },
  watch: {
    "r.turn"() {
      this.failed = false;
    },
    "r.phase"(next, prev) {
      if (next === "done" && prev === "voting" && this.winner) {
        this.celebrate = true;
        this.end = setTimeout(() => (this.celebrate = false), 1900);
      }
    },
  },
  beforeUnmount() {
    clearTimeout(this.end);
  },
  methods: {
    act(op) {
      this.$emit("action", op, { code: this.r.code });
    },
    cast(yes) {
      this.$emit("action", "ballot", {
        code: this.r.code,
        turn: this.r.turn,
        id: this.r.current,
        yes,
      });
    },
  },
};
</script>
<style scoped>
.live-round {
  position: relative;
  overflow: hidden;
}
.lobby {
  text-align: center;
  padding: 26px 4px;
  background: #fff8e9;
  border-radius: 18px;
}
.lobby strong {
  display: block;
  font: 700 clamp(26px, 5vw, 44px) monospace;
  letter-spacing: 0.09em;
  margin: 12px 0;
  color: #ae360b;
}
.lobby small,
.decision small {
  display: block;
  margin: 10px 0;
  color: #745640;
}
.draw {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
  gap: clamp(14px, 3vw, 36px);
  align-items: center;
  padding: 14px 0;
  animation: reveal 0.35s ease-out;
}
.draw .dishes {
  display: grid;
  grid-template-columns: 2fr 1fr;
  grid-template-rows: 1fr 1fr;
  gap: 4px;
  aspect-ratio: 1.5;
  overflow: hidden;
  border-radius: 20px;
  background: #ffe7bb;
  border: 0;
  padding: 0;
  width: 100%;
  color: #953919;
}
.dishes span {
  overflow: hidden;
  min-width: 0;
  min-height: 0;
}
.dishes span:first-child {
  grid-row: span 2;
}
.dishes span:only-child,
.dishes b,
.cover {
  grid-area: 1/1/3/3;
  align-self: center;
}
.crop {
  width: 195%;
  margin-left: -47.5%;
}
.dishes span:only-child .crop {
  width: 100%;
  margin: 0;
}
.dishes img {
  display: block;
  max-width: none;
}
.cover {
  width: 100%;
  height: 100%;
  object-fit: cover;
}
.options {
  display: flex;
  gap: 10px;
}
.options button {
  flex: 1;
  font-size: 17px;
  padding: 13px;
}
.decision h2 {
  color: #c93e10;
  margin: 8px 0;
}
.decision h3 {
  font-size: clamp(19px, 2vw, 26px);
  margin: 5px 0;
}
.decision p {
  margin: 9px 0;
}
.meter {
  height: 5px;
  border-radius: 9px;
  background: #f0e8df;
  margin-top: 22px;
  overflow: hidden;
}
.meter i {
  display: block;
  height: 100%;
  background: #d54b16;
  transition: width 0.3s;
}
.fireworks {
  position: absolute;
  inset: 0;
  pointer-events: none;
}
.fireworks span {
  position: absolute;
  left: 20%;
  top: 40%;
}
.fireworks span:nth-child(2) {
  left: 76%;
  top: 35%;
}
.fireworks span:nth-child(3) {
  left: 49%;
  top: 60%;
}
.fireworks i {
  position: absolute;
  width: 6px;
  height: 13px;
  border-radius: 4px;
  background: #ffb300;
  opacity: 0;
  animation: burst 0.95s var(--delay) ease-out;
}
.fireworks i:nth-child(3n) {
  background: #007966;
}
.fireworks i:nth-child(3n + 1) {
  background: #ff5827;
}
@keyframes burst {
  0% {
    opacity: 1;
    transform: rotate(var(--angle)) translateY(3px);
  }
  70% {
    opacity: 1;
  }
  100% {
    opacity: 0;
    transform: rotate(var(--angle)) translateY(var(--dist)) scale(0.5);
  }
}
@keyframes reveal {
  from {
    opacity: 0.2;
    transform: translateY(10px);
  }
}
@media (max-width: 700px) {
  .draw {
    grid-template-columns: 1fr;
    gap: 4px;
  }
  .draw .dishes {
    max-width: 360px;
    margin: auto;
  }
}
@media (prefers-reduced-motion: reduce) {
  .draw,
  .fireworks i {
    animation: none;
  }
}
</style>
