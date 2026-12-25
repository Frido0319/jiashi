<script setup>
import Admission from "./Admission.vue";
import { ref, onMounted, watch } from "vue";
import { compress } from "./compress";
const props = defineProps([
  "media",
  "frame",
  "allShops",
  "shop",
  "send",
  "refresh",
]);
const emit = defineEmits(["menu", "tell", "detail"]);
const form = ref({ ...props.shop }),
  stats = ref({}),
  dishes = ref([]),
  reviews = ref([]),
  busy = ref(false),
  error = ref("");
let version = 0;
watch(
  () => props.shop,
  (shop) => {
    form.value = { ...shop };
    load();
  },
);
async function load() {
  const rev = ++version;
  error.value = "";
  const id = props.shop.id;
  try {
    const [s, r, m] = await Promise.all([
      props.send({ op: "storeRead", id }),
      props.send({ op: "reviews", id }),
      props.send({ op: "menu", id }),
    ]);
    if (rev !== version) return;
    dishes.value = m.items;
    stats.value = s;
    reviews.value = r.items;
  } catch (e) {
    error.value = e.message;
  }
}
const section = ref("经营概览"),
  drafts = ref({});
async function reply(r) {
  if (busy.value || !drafts.value[r.id]?.trim()) return;
  busy.value = true;
  error.value = "";
  try {
    await props.send({
      op: "reply",
      id: r.id,
      version: r.version,
      body: drafts.value[r.id],
    });
    drafts.value[r.id] = "";
    emit("tell", "回复已送审");
    await load();
  } catch (e) {
    emit("tell", e.message);
  } finally {
    busy.value = false;
  }
}
onMounted(load);
async function file(e) {
  const f = e.target.files?.[0];
  if (!f) return;
  busy.value = true;
  error.value = "";
  try {
    form.value.cover = await compress(f);
  } catch (e) {
    error.value = e.message;
  } finally {
    busy.value = false;
    e.target.value = "";
  }
}
async function save() {
  busy.value = true;
  error.value = "";
  const { id, name, addr, price, hours, cover } = form.value;
  try {
    await props.send({
      op: "storeSave",
      id,
      name,
      addr,
      price: price === "" ? null : price,
      hours,
      cover,
    });
    await props.refresh();
    emit("tell", "店铺资料已更新");
  } catch (e) {
    error.value = e.message;
  } finally {
    busy.value = false;
  }
}
</script>
<template>
  <div class="store-portal">
    <p v-if="error" role="alert">{{ error }}</p>
    <div class="row work-title">
      <div>
        <small>{{ shop.area }}　/　{{ shop.kind }}</small>
        <h1>{{ shop.name }}</h1>
      </div>
      <button @click="emit('detail')">预览门店 ↗</button>
    </div>
    <div class="workspace-nav">
      <button
        v-for="t in ['经营概览', '店铺管理', '菜品管理', '顾客评价']"
        :key="t"
        :aria-pressed="section === t"
        @click="t === '菜品管理' ? emit('menu', shop) : (section = t)"
      >
        {{ t }}
      </button>
    </div>
    <div class="sp-columns" v-if="section === '店铺管理'">
      <article>
        <div class="row">
          <h2>店铺资料</h2>
        </div>
        <form @submit.prevent="save">
          <p>{{ shop.addr || "详细地址待补充，请提交门店资料变更" }}</p>
          <label
            >营业时间<input
              required
              maxlength="100"
              v-model.trim="form.hours"
              placeholder="如 周一至周日 10:00–21:00"
          /></label>
          <label
            >参考人均（元）<input
              type="number"
              min="0.01"
              max="999999.99"
              step="0.01"
              v-model="form.price"
              placeholder="未知可留空"
          /></label>
          <label
            >门店照片 · 仅上传有权使用的照片<input
              :disabled="busy"
              type="file"
              accept="image/jpeg,image/png,image/webp"
              @change="file"
          /></label>
          <div v-if="form.cover">
            <img
              class="store-photo"
              :src="form.cover"
              alt="门店照片预览"
            /><button type="button" @click="form.cover = null">移除照片</button>
          </div>

          <button class="primary" :disabled="busy">
            {{ busy ? "处理中…" : "保存资料" }}
          </button>
        </form>
      </article>
      <Admission
        :owner="shop.id"
        :shops="allShops"
        :send="send"
        :refresh="refresh"
      />
    </div>
    <div v-else>
      <div v-if="section === '经营概览'" class="overview">
        <article class="summary">
          <div class="row">
            <h2>顾客评分</h2>
            <button @click="load">刷新</button>
          </div>
          <strong class="sp-score">{{ stats.score ?? "—" }}</strong> / 5　{{
            stats.count ?? 0
          }}
          条公开短评
          <div
            class="sp-line"
            v-for="(title, key) in {
              taste: '口味',
              value: '性价比',
              service: '服务',
            }"
            :key="key"
          >
            {{ title }}<meter :value="stats[key] || 0" min="0" max="5" /><b>{{
              stats[key] ?? "—"
            }}</b>
          </div>
          <div class="indicators">
            <div
              v-for="(value, label) in {
                收藏人数: stats.favorites,
                全票选中场次: stats.matches,
              }"
              :key="label"
            >
              <small>{{ label }}</small
              ><strong>{{ value ?? "—" }}</strong>
            </div>
          </div>
          <button class="link" @click="section = '顾客评价'">
            查看评价与回复 →
          </button>
        </article>
        <article>
          <div class="row">
            <h2>
              招牌菜 <small>{{ dishes.length }} / 3</small>
            </h2>
            <button v-if="dishes.length < 3" @click="emit('menu', shop, 0)">
              ＋ 新增菜品
            </button>
          </div>
          <div class="dish" v-for="(d, i) in dishes" :key="d.pos">
            <div class="thumb">
              <img v-if="d.photo" :src="d.photo" :alt="d.name" />
              <img
                v-else-if="media(shop)?.[2].length === 3"
                class="crop"
                :style="frame(shop, i)"
                :src="'/local-cover/' + shop.id"
                :alt="d.name"
              />
              <span v-else>0{{ i + 1 }}</span>
            </div>
            <div>
              <strong>{{ d.name }}</strong
              ><small>{{
                d.price ? "¥" + d.price + " / " + d.unit : "待补单价"
              }}</small>
            </div>
            <button
              :aria-label="'编辑 ' + d.name"
              @click="emit('menu', shop, d.pos)"
            >
              编辑
            </button>
          </div>
          <p v-if="!dishes.length">
            添加第一道招牌菜，让同学看到菜品照片和价格。
          </p>
        </article>
        <article class="daily">
          <div>
            <small>营业时间</small><strong>{{ shop.hours || "待补充" }}</strong>
          </div>
          <div>
            <small>人均消费</small
            ><strong>{{ shop.price ? "¥" + shop.price : "待补充" }}</strong>
          </div>
          <button @click="section = '店铺管理'">修改营业资料 →</button>
        </article>
      </div>
      <article v-else-if="section === '顾客评价'">
        <button @click="load">刷新评价</button>
        <p v-if="!reviews.length">还没有公开评价</p>
        <div v-for="r in reviews" :key="r.id" class="comment">
          <b>口味 {{ r.taste }}　服务 {{ r.service }}　性价比 {{ r.value }}</b>
          <p>{{ r.note }}</p>
          <p v-if="r.reply">
            {{
              { approved: "已公开", pending: "待审核", rejected: "已驳回" }[
                r.replyState
              ]
            }}
            · {{ r.reply }}
          </p>
          <form @submit.prevent="reply(r)">
            <input
              required
              maxlength="240"
              placeholder="回复这条评价"
              v-model.trim="drafts[r.id]"
            /><button :disabled="busy || !drafts[r.id]" class="primary">
              提交回复
            </button>
          </form>
        </div>
      </article>
    </div>
  </div>
</template>
<style scoped>
.store-portal .overview {
  display: grid;
  grid-template-columns: 1fr 1.22fr;
  gap: 18px;
}
.store-portal .overview article {
  margin: 0;
  max-width: none;
  min-width: 0;
  padding: 24px;
}
.overview h2 {
  margin: 0;
  font-size: 20px;
}
.indicators,
.daily {
  display: flex;
  align-items: center;
  gap: 20px;
  flex-wrap: wrap;
}
.indicators {
  padding: 14px 0;
  margin-top: 18px;
  border-top: 1px solid #ebe6df;
}
.indicators > div,
.daily > div {
  flex: 1;
}
.indicators strong,
.daily strong,
.dish small {
  display: block;
}
.indicators strong {
  font-size: 23px;
}
.overview .daily {
  grid-column: 1/-1;
}
.overview button.link {
  border: 0;
  padding: 0;
  color: var(--orange);
  font-weight: 700;
}
.dish {
  display: grid;
  grid-template-columns: 72px 1fr auto;
  align-items: center;
  gap: 16px;
  padding: 16px 0;
  border-bottom: 1px solid #eee9de;
}
.dish:last-child {
  border: 0;
  padding-bottom: 0;
}
.thumb {
  width: 72px;
  height: 51px;
  background: #f8edda;
  border-radius: 14px;
  overflow: hidden;
  text-align: center;
  line-height: 51px;
  font-weight: 700;
  color: #9c5724;
}
.store-portal .dish .thumb img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
  max-width: none;
  max-height: none;
  border-radius: 0;
  margin: 0;
}
.store-portal .dish .thumb img.crop {
  height: auto;
}
@media (max-width: 760px) {
  .store-portal .overview {
    grid-template-columns: 100%;
    gap: 12px;
  }
  .store-portal .overview article {
    padding: 16px;
  }
  .dish {
    grid-template-columns: 56px 1fr auto;
    gap: 10px;
  }
  .thumb {
    width: 56px;
    height: 40px;
    line-height: 40px;
  }
  .daily > div:first-child {
    flex-basis: 100%;
  }
}

.comment {
  border-top: 1px solid #eee;
  padding: 18px 0;
}
.comment input {
  width: min(95%, 460px);
  box-sizing: border-box;
}
.store-portal article {
  max-width: 760px;
  margin: 16px auto;
}

.store-portal {
  overflow-wrap: anywhere;
}
.sp-columns {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
  align-items: start;
  gap: 22px;
}
.store-portal .sp-columns > * {
  width: 100%;
  box-sizing: border-box;
  margin: 16px 0;
  min-width: 0;
}
.sp-columns article {
  padding: 22px;
  border-radius: 18px;
  background: white;
  margin-bottom: 18px;
}
.sp-columns h2 {
  font-size: 19px;
  margin: 0;
}
.sp-columns form {
  display: grid;
  gap: 14px;
  margin-top: 18px;
  grid-template-columns: minmax(0, 1fr);
}
.sp-columns label {
  display: grid;
  gap: 6px;
  min-width: 0;
  font-size: 14px;
}
.sp-columns input {
  box-sizing: border-box;
  width: 100%;
  min-width: 0;
  padding: 10px;
}
.sp-score {
  display: inline-block;
  margin: 14px 0;
  font-size: 40px;
  color: #b43e12;
}
.sp-line {
  display: grid;
  grid-template-columns: 54px 1fr 32px;
  align-items: center;
  gap: 10px;
  margin-bottom: 10px;
}
.sp-line meter {
  width: 100%;
  accent-color: #1b513b;
}
.sp-notes {
  max-height: 255px;
  overflow: auto;
}
.sp-notes p {
  border-top: 1px solid #eee;
  padding-top: 10px;
}
[role="alert"] {
  color: #a33210;
}
@media (max-width: 760px) {
  .sp-columns {
    display: block;
  }
  .sp-columns article {
    padding: 16px;
  }
  .sp-columns .row {
    flex-wrap: wrap;
  }
}
</style>
