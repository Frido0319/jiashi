<script setup>
import Admission from "./Admission.vue";
import { ref, onMounted } from "vue";
import { compress } from "./compress";
const props = defineProps(["allShops", "shop", "send", "refresh"]);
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
const section = ref("经营概览"),
  drafts = ref({});
async function reply(r) {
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
    <small>商家中心　/　{{ shop.area }} · {{ shop.kind }}</small>
    <h1>{{ shop.name }}</h1>
    <div class="ja-tabs">
      <button
        v-for="t in ['经营概览', '店铺管理', '菜品管理', '顾客评价']"
        :key="t"
        :class="{ dark: section === t }"
        @click="section = t"
      >
        {{ t }}
      </button>
    </div>
    <div class="sp-columns" v-if="section === '店铺管理'">
      <article>
        <div class="row">
          <h2>店铺资料</h2>
          <button @click="emit('detail')">查看门店 ↗</button>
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
      <article v-if="section === '经营概览'">
        <p>
          收藏人数　<b>{{ stats.favorites ?? 0 }}</b
          >　　　 选餐喜欢次数　<b>{{ stats.likes ?? 0 }}</b>
        </p>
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
      </article>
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
            /><button class="primary">提交回复</button>
          </form>
        </div>
      </article>
      <article v-else>
        <div class="row">
          <h2>本店推荐菜</h2>
          <button class="dark" @click="emit('menu', shop)">管理菜品</button>
        </div>
        <p v-for="(d, i) in shop.dishes" :key="d">{{ i + 1 }}　{{ d }}</p>
        <small>最多三道，可维护价格、单位和照片。</small>
      </article>
    </div>
  </div>
</template>
<style scoped>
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
