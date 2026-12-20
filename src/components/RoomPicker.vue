<script setup>
import { computed, ref } from "vue";
const props = defineProps(["shops", "picks", "media", "frame", "busy"]);
const emit = defineEmits(["pick", "create"]);
const budget = ref(""),
  preferences = ref([]);
const kinds = computed(() => [...new Set(props.shops.map((s) => s.kind))]);
const invalid = computed(
  () =>
    budget.value !== "" &&
    (!Number.isFinite(+budget.value) ||
      +budget.value < 0.01 ||
      +budget.value > 999999.99 ||
      !/^\d+(\.\d{1,2})?$/.test(String(budget.value))),
);
const pool = computed(() =>
  props.shops.filter(
    (s) =>
      (!preferences.value.length || preferences.value.includes(s.kind)) &&
      (budget.value === "" || (s.price != null && s.price <= +budget.value)),
  ),
);
const selected = computed(() =>
  props.picks.map((id) => props.shops.find((s) => s.id === id)).filter(Boolean),
);
const excluded = computed(() =>
  selected.value.filter((s) => !pool.value.includes(s)),
);
const hint = computed(() => {
  if (invalid.value) return "人均上限须为正数，最多两位小数";
  if (pool.value.length < 2)
    return "符合条件的餐厅不足 2 家，请放宽预算或多选菜系";
  if (excluded.value.length)
    return "有 " + excluded.value.length + " 家已选餐厅不符合当前条件";
  if (!selected.value.length) return "请选择 2 至 8 家餐厅，或直接随机选店";
  if (selected.value.length === 1) return "再选 1 家就能创建房间";
  return "";
});
function choose(id) {
  if (props.busy) return;
  const ids = props.picks;
  if (ids.includes(id))
    emit(
      "pick",
      ids.filter((x) => x !== id),
    );
  else if (ids.length < 8) emit("pick", [...ids, id]);
}
function draw() {
  const ids = pool.value.map((s) => s.id);
  if (props.busy || invalid.value || ids.length < 2) return;
  for (let i = ids.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [ids[i], ids[j]] = [ids[j], ids[i]];
  }
  const chosen = ids.slice(0, 5);
  if (
    ids.length > 5 &&
    props.picks.length === 5 &&
    chosen.every((id) => props.picks.includes(id))
  )
    chosen[0] = ids[5];
  emit("pick", chosen);
}
function toggle(kind) {
  const a = preferences.value;
  preferences.value = a.includes(kind)
    ? a.filter((k) => k !== kind)
    : [...a, kind];
}
function reset() {
  budget.value = "";
  preferences.value = [];
}
function create() {
  if (!props.busy && !hint.value)
    emit("create", {
      ids: [...props.picks],
      budget: budget.value === "" ? null : +budget.value,
    });
}
</script>
<template>
  <div class="rp">
    <div class="choices">
      <div class="row">
        <h2>
          挑选餐厅 <small>{{ pool.length }} 家可选</small>
        </h2>
        <button
          class="shuffle"
          :disabled="busy || invalid || pool.length < 2"
          @click="draw"
        >
          <svg
            width="17"
            height="17"
            viewBox="0 0 24 24"
            aria-hidden="true"
            fill="none"
            stroke="currentColor"
            stroke-width="2"
            stroke-linecap="round"
            stroke-linejoin="round"
          >
            <path
              d="M3 6h2q3 0 7 6t7 6h2m-3-3 3 3-3 3M3 18h2q2 0 4-3m6-6q2-3 4-3h2m-3-3 3 3-3 3"
            />
          </svg>
          随机选店{{
            pool.length >= 2 ? " · " + Math.min(5, pool.length) + " 家" : ""
          }}
        </button>
      </div>
      <div class="price">
        <label
          >人均上限 <span>¥</span
          ><input
            type="number"
            placeholder="不限"
            min="0.01"
            max="999999.99"
            step="0.01"
            v-model="budget"
            :aria-invalid="invalid"
        /></label>
        <button
          v-for="cap in [30, 50, 80]"
          :key="cap"
          :aria-pressed="budget === cap"
          @click="budget = budget === cap ? '' : cap"
        >
          ¥{{ cap }}
        </button>
        <button
          v-if="budget !== '' || preferences.length"
          class="clear"
          @click="reset"
        >
          重置条件
        </button>
      </div>
      <div class="kinds" role="group" aria-label="菜系偏好，可多选">
        <button :aria-pressed="!preferences.length" @click="preferences = []">
          不限菜系
        </button>
        <button
          v-for="k in kinds"
          :key="k"
          :aria-pressed="preferences.includes(k)"
          @click="toggle(k)"
        >
          {{ k }}
        </button>
      </div>
      <div class="matches">
        <button
          v-for="s in pool"
          :key="s.id"
          class="choice"
          :aria-pressed="picks.includes(s.id)"
          :disabled="busy || (!picks.includes(s.id) && picks.length >= 8)"
          @click="choose(s.id)"
        >
          <span class="photo"
            ><img v-if="s.cover" :src="s.cover" alt="" /><img
              v-else-if="media(s)"
              class="clip"
              :src="'/local-cover/' + s.id"
              alt=""
              :style="frame(s, 0)"
            /><span v-else>{{ s.kind.slice(0, 2) }}</span></span
          >
          <span class="info"
            ><strong>{{ s.name }}</strong
            ><small
              >{{ s.kind }} ·
              {{ s.price ? "人均 ¥" + s.price : "价格待核" }}</small
            ></span
          >
          <b aria-hidden="true">{{ picks.includes(s.id) ? "✓" : "＋" }}</b>
        </button>
      </div>
      <p v-if="pool.length < 2" role="status">{{ hint }}</p>
    </div>
    <aside>
      <div class="row">
        <h3>
          本次选餐 <small>{{ selected.length }} / 8</small>
        </h3>
        <button
          v-if="selected.length"
          class="clear"
          :disabled="busy"
          @click="emit('pick', [])"
        >
          清空
        </button>
      </div>
      <div class="basket">
        <button
          v-for="s in selected"
          :key="s.id"
          :aria-label="'移除 ' + s.name"
          :class="{ outside: excluded.includes(s) }"
          @click="choose(s.id)"
        >
          <span
            >{{ s.name
            }}<small v-if="excluded.includes(s)"> · 不符合条件</small></span
          >
          ×
        </button>
      </div>
      <p v-if="budget !== '' && !invalid">
        预算会带入你的投票，结算按全组最低上限。
      </p>
      <p aria-live="polite" v-if="hint">{{ hint }}</p>
      <button
        v-if="excluded.length && !invalid && pool.length >= 2"
        class="clear"
        @click="
          emit(
            'pick',
            selected.filter((s) => !excluded.includes(s)).map((s) => s.id),
          )
        "
      >
        移除不符合条件的餐厅
      </button>
      <button class="primary create" :disabled="!!hint || busy" @click="create">
        {{
          busy
            ? "处理中…"
            : selected.length === 1
              ? "还需选择 1 家"
              : "创建房间" +
                (selected.length ? " · " + selected.length + " 家" : "")
        }}
      </button>
    </aside>
  </div>
</template>
<style scoped>
.rp {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(260px, 29%);
  align-items: start;
  gap: 22px;
  margin-bottom: 24px;
}
.rp h2,
.rp h3 {
  margin: 0;
}
.rp h2 {
  font-size: 22px;
}
.rp small {
  font-weight: 400;
}
.rp button {
  font-size: 14px;
}
.rp .shuffle {
  display: flex;
  align-items: center;
  gap: 7px;
  background: #194a39;
  color: #fff;
  border-color: #194a39;
}
.price,
.kinds,
.price label {
  display: flex;
  align-items: center;
  gap: 7px;
  flex-wrap: wrap;
}
.rp .price {
  margin: 18px 0 12px;
}
.rp .price label {
  margin: 0;
  font-size: 14px;
  font-weight: 600;
}
.rp .price input {
  width: 92px;
  min-width: 0;
  padding: 8px;
}
.rp .price button,
.rp .kinds button {
  padding: 7px 12px;
  border-radius: 24px;
}
.rp .kinds button {
  font-size: 13px;
}
.rp button[aria-pressed="true"] {
  background: #fff0e5;
  color: #a03918;
  border-color: #d75d34;
}
.rp .clear {
  border: 0;
  color: #99421e;
  background: none;
  padding: 5px;
}
.matches {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 10px;
  margin-top: 18px;
}
.rp .choice {
  display: grid;
  grid-template-columns: 64px 1fr 23px;
  text-align: left;
  align-items: center;
  gap: 11px;
  padding: 12px;
  border-radius: 15px;
  min-height: 90px;
}
.rp .choice:hover:not(:disabled) {
  border-color: var(--orange);
}
.rp .choice b {
  background: #f6f5ef;
  border-radius: 50%;
  line-height: 23px;
  text-align: center;
}
.rp .choice[aria-pressed="true"] b {
  background: var(--orange);
  color: white;
}
.info {
  overflow-wrap: anywhere;
}
.info small {
  display: block;
  margin-top: 4px;
  font-size: 12px;
}
.photo {
  position: relative;
  display: grid;
  place-items: center;
  width: 64px;
  height: 48px;
  overflow: hidden;
  border-radius: 10px;
  background: #f8ead5;
  color: #8d491c;
}
.photo img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}
.photo .clip {
  position: absolute;
  top: 0;
  left: 0;
  height: auto;
  max-width: none;
}
.rp aside {
  background: white;
  position: sticky;
  top: 16px;
  padding: 20px;
  border-radius: 18px;
  border: 1px solid #e6e1d8;
}
.rp .basket button {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 6px;
  text-align: left;
  width: 100%;
  border: none;
  border-bottom: 1px solid #eee9df;
  border-radius: 0;
  padding: 11px 0;
  overflow-wrap: anywhere;
}
.rp .outside,
.rp .outside small {
  color: #ac3915;
}
.rp .create {
  width: 100%;
  margin-top: 10px;
  font-weight: bold;
}
.rp aside p {
  font-size: 13px;
  margin: 12px 0 4px;
}
@media (max-width: 990px) {
  .matches {
    grid-template-columns: 1fr;
  }
}
@media (max-width: 720px) {
  .rp {
    display: flex;
    flex-direction: column;
    gap: 10px;
  }
  .rp .choices,
  .rp aside {
    width: 100%;
  }
  .rp aside {
    bottom: 6px;
    top: auto;
    z-index: 3;
    padding: 10px 14px;
    box-shadow: 0 3px 16px #382b1412;
  }
  .rp aside p {
    margin: 4px 0;
  }
  .rp .basket {
    display: flex;
    overflow: auto;
    gap: 8px;
  }
  .rp .basket button {
    flex: none;
    width: auto;
    font-size: 12px;
    padding: 5px;
  }
  .rp .basket span {
    max-width: 142px;
    overflow: hidden;
    white-space: nowrap;
    text-overflow: ellipsis;
  }
  .rp .price button {
    padding: 6px 9px;
  }
  .rp .price input {
    width: 70px;
  }
  .rp .choice {
    min-height: 72px;
    padding: 9px;
  }
  .rp .shuffle {
    font-size: 13px;
    padding: 9px;
  }
  .rp h2 {
    font-size: 18px;
  }
}
</style>
