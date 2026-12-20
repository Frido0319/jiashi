<script setup>
import { ref, onMounted } from "vue";
import { compress } from "./compress";
const props = defineProps(["shop", "send", "refresh"]);
const emit = defineEmits(["menu", "tell", "detail"]);
const form = ref({ ...props.shop }),
  stats = ref({}),
  reviews = ref([]),
  busy = ref(false),
  error = ref("");
async function load() {
  const id = props.shop.id;
  try {
    const [s, r] = await Promise.all([
      props.send({ op: "storeRead", id }),
      props.send({ op: "reviews", id }),
    ]);
    stats.value = s;
    reviews.value = r.items;
  } catch (e) {
    error.value = e.message;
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
    <small>商家中心　/　{{ shop.area }} · {{ shop.kind }}</small>
    <h1>{{ shop.name }}</h1>
    <div class="sp-columns">
      <article>
        <div class="row">
          <h2>店铺资料</h2>
          <button @click="emit('detail')">查看门店 ↗</button>
        </div>
        <form @submit.prevent="save">
          <label
            >店名<input required maxlength="100" v-model.trim="form.name"
          /></label>
          <label
            >详细地址<input required maxlength="160" v-model.trim="form.addr"
          /></label>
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
          <p v-if="error" role="alert">{{ error }}</p>
          <button class="primary" :disabled="busy">
            {{ busy ? "处理中…" : "保存资料" }}
          </button>
        </form>
      </article>
      <div>
        <article>
          <div class="row">
            <h2>顾客评分</h2>
            <button @click="load">刷新评分</button>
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
          <p v-if="!stats.count">暂无已通过审核的短评</p>
          <div class="sp-notes">
            <p v-for="(r, i) in reviews" :key="i">{{ r.note }}</p>
          </div>
        </article>
        <article>
          <div class="row">
            <h2>本店推荐菜</h2>
            <button class="dark" @click="emit('menu', shop)">管理菜品</button>
          </div>
          <p v-for="(d, i) in shop.dishes" :key="d">{{ i + 1 }}　{{ d }}</p>
          <small>最多三道，可维护价格、单位和照片。</small>
        </article>
      </div>
    </div>
  </div>
</template>
<style scoped>
.store-portal {
  overflow-wrap: anywhere;
}
.sp-columns {
  display: grid;
  grid-template-columns: 1.14fr 1fr;
  gap: 22px;
}
.sp-columns > * {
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
