<template>
  <div class="eat">
    <header :inert="!!(detail || edit || form)">
      <div class="bar">
        <a class="brand" @click="go('explore')"><span>食</span>嘉食记</a>
        <span class="role-name" v-if="me.store || me.manager">{{
          me.store ? "商家中心" : "平台管理"
        }}</span>
        <nav v-else>
          <button
            v-for="(label, key) in tabs"
            :key="key"
            :class="{ on: page === key || (key === 'mine' && personal[page]) }"
            @click="go(key)"
          >
            {{ label }}
          </button>
        </nav>
        <select
          v-if="demo"
          aria-label="本机演示身份"
          @change="switchUser($event.target.value)"
          :value="me.uid"
        >
          <option value="demo_zhang">演示 · 小张</option>
          <option value="demo_li">演示 · 小郭</option>
          <option value="demo_apply">演示 · 入驻体验</option>
          <option value="demo_owner">演示 · 商家</option>
          <option value="admin">演示 · 管理员</option></select
        ><b v-else>{{ me.label }}</b>
      </div>
    </header>
    <div v-if="msg" role="status" class="toast" @click="msg = ''">
      {{ msg }}
    </div>
    <main :inert="!!(detail || edit || form)">
      <template v-if="me.uid && !me.manager && !me.store">
        <section v-if="page === 'mine'" class="profile">
          <small>嘉食记　/　个人中心</small>
          <h1>{{ me.label }}，今天吃得怎么样？</h1>
          <button v-for="(name, key) in personal" :key="key" @click="go(key)">
            <strong>{{ name }}</strong
            ><span
              >{{
                {
                  stars: shops.filter((s) => s.fav).length + " 家餐厅",
                  diary: meals.length + " 次记录",
                  stats: "查看消费与偏好",
                  apply: "认领、新店与进度",
                }[key]
              }}　↗</span
            >
          </button>
        </section>
        <button v-if="personal[page]" @click="go('mine')">← 返回我的</button>
        <Admission
          v-if="page === 'apply'"
          :shops="shops"
          :send="requestFood"
          :refresh="refresh"
        />
        <section v-if="!me.store && (page === 'explore' || page === 'stars')">
          <div class="hero" v-if="page === 'explore'">
            <div>
              <small>同济大学　 /　 嘉定校区</small>
              <h1>今天，去哪吃？</h1>
              <p>从 {{ shops.length }} 家候选店里挑几家，和朋友一起选。</p>
              <button class="primary" @click="go('room')">发起选餐　↗</button>
              <button @click="randomPick">随机挑一家</button>
            </div>
            <svg viewBox="0 0 420 240" aria-hidden="true">
              <ellipse cx="206" cy="136" rx="146" ry="100" fill="#efae64" />
              <ellipse cx="206" cy="121" rx="146" ry="100" fill="#fff9ea" />
              <ellipse cx="206" cy="121" rx="124" ry="82" fill="#ac3c21" />
              <ellipse cx="206" cy="118" rx="119" ry="76" fill="#ea6535" />
              <g
                fill="none"
                stroke="#ffcd65"
                stroke-width="7"
                stroke-linecap="round"
              >
                <path
                  v-for="j in 6"
                  :key="j"
                  :transform="'translate(0 ' + j * 9 + ')'"
                  d="M109 101 Q130 67 174 94 T241 76 Q256 56 285 70"
                />
              </g>
              <g transform="rotate(-22 155 91)">
                <ellipse cx="155" cy="91" rx="52" ry="36" fill="#fffae1" />
                <ellipse cx="156" cy="91" rx="27" ry="22" fill="#ffb32c" />
              </g>
              <g fill="#387b51">
                <ellipse
                  v-for="j in 5"
                  :key="j"
                  cx="267"
                  cy="155"
                  rx="14"
                  ry="33"
                  :transform="'rotate(' + j * 35 + ' 242 144)'"
                />
              </g>
              <g stroke="#532e21" stroke-width="7" stroke-linecap="round">
                <path d="M214 120L388 6 M221 132L405 25" />
              </g>
            </svg>
          </div>
          <h2>
            {{ page === "stars" ? "我的收藏" : "附近餐厅" }}
            <small>{{ visible.length }} 家</small>
          </h2>
          <form class="filters" @submit.prevent="search">
            <input type="search" placeholder="搜索店名或菜品" v-model="q" />
            <div class="kp">
              <k-picker
                :key="pickerRev"
                v-model="kind"
                placeholder="全部类别"
                :request-option="pickerOptions"
              />
            </div>
            <button
              type="button"
              :aria-expanded="more"
              :class="{ selected: more || advanced }"
              @click="more = !more"
            >
              筛选 {{ advanced || "" }} {{ more ? "−" : "＋" }}
            </button>
            <button type="button" v-if="q || kind || advanced" @click="reset">
              重置
            </button>
            <div v-show="more" class="extras">
              <span>人均</span
              ><input
                type="number"
                min="0"
                step="any"
                placeholder="最低人均"
                v-model="lo"
              />—<input
                type="number"
                min="0"
                step="any"
                placeholder="最高人均"
                v-model="hi"
              />
              <button
                type="button"
                :aria-pressed="recent"
                :class="{ selected: recent }"
                @click="
                  recent = !recent;
                  search();
                "
              >
                近 7 天没吃过 {{ recent ? "✓" : "" }}
              </button>
              <select
                v-if="zones.length > 2"
                v-model="area"
                aria-label="选择商圈"
              >
                <option v-for="z in zones" :key="z" :value="z">
                  {{ z === "全部" ? "全部商圈" : z }}
                </option>
              </select>
            </div>
          </form>
          <div class="grid">
            <article v-for="s in visible.slice(0, limit)" :key="s.id">
              <button
                v-if="s.cover"
                class="store-cover"
                @click="showDish(s, 0)"
              >
                <img :src="s.cover" :alt="s.name" />
              </button>
              <div
                v-else-if="media(s)"
                class="foodpic"
                :class="{ solo: !photos(s) }"
              >
                <button
                  v-for="j in photos(s) ? 3 : 1"
                  :key="j"
                  class="plate"
                  :aria-label="'查看 ' + (photos(s) ? s.dishes[j - 1] : s.name)"
                  @click="showDish(s, j - 1)"
                >
                  <img
                    :src="'/local-cover/' + s.id"
                    :alt="photos(s) ? s.dishes[j - 1] : s.name"
                    :style="frame(s, j - 1)"
                    loading="lazy"
                    @error="delete covers[s.id]"
                  />
                  <span v-if="j === 1 && photos(s)">{{ s.dishes[0] }}</span>
                </button>
              </div>
              <div class="row">
                <span class="tag">{{ s.kind }}</span
                ><button
                  class="heart"
                  :aria-label="s.fav ? '取消收藏' : '收藏'"
                  @click="mutate('star', { id: s.id })"
                >
                  {{ s.fav ? "♥" : "♡" }}
                </button>
              </div>
              <h3 @click="detail = s.id">{{ s.name }}</h3>
              <div class="row">
                <b class="price">{{ price(s) }}</b
                ><small>{{ s.area }}</small>
              </div>
              <p v-if="photos(s)" class="dishlinks">
                <button
                  v-for="(name, i) in s.dishes"
                  :key="i"
                  @click="showDish(s, i)"
                >
                  {{ name }}
                </button>
              </p>
              <p v-else>
                {{
                  s.dishes.length
                    ? "可参考 · " + s.dishes.join(" / ")
                    : s.addr || "菜品信息待补充"
                }}
              </p>
              <div class="row">
                <button @click="detail = s.id">查看详情</button
                ><button
                  :class="{ selected: picks.includes(s.id) }"
                  @click="toggle(s.id)"
                >
                  {{ picks.includes(s.id) ? "✓ 已选" : "＋ 加入选餐" }}
                </button>
              </div>
            </article>
          </div>
          <p v-if="!visible.length">
            {{
              page === "stars" && !shops.some((s) => s.fav)
                ? "还没有收藏，点击餐厅右上角的爱心即可收藏。"
                : "没有符合条件的餐厅，试试其他关键词或价格范围。"
            }}
            <button
              @click="
                page === 'stars' && !shops.some((s) => s.fav)
                  ? go('explore')
                  : reset()
              "
            >
              {{
                page === "stars" && !shops.some((s) => s.fav)
                  ? "去发现美食"
                  : "清空条件"
              }}
            </button>
          </p>
          <button v-if="visible.length > limit" @click="limit += 12">
            再看 12 家 ↓
          </button>
          <button class="float primary" v-if="picks.length" @click="go('room')">
            已选 {{ picks.length }} 家　去选餐 →
          </button>
        </section>
        <section v-if="page === 'room'">
          <div class="row room-head">
            <h1>一起吃</h1>
            <form
              class="join-code"
              @submit.prevent="
                mutate('join', { code: code.trim().toUpperCase() })
              "
            >
              <input
                placeholder="8 位房间号"
                aria-label="8 位房间号"
                required
                pattern="[0-9a-fA-F]{8}"
                maxlength="8"
                v-model.trim="code"
              />
              <button class="dark" :disabled="busy || code.length !== 8">
                加入房间
              </button>
            </form>
          </div>
          <div v-if="rooms.length" class="row room-tools">
            <button @click="choosing = !showPicker">
              {{ showPicker ? "收起选店" : "＋ 创建新房间" }}
            </button>
            <button @click="refresh">刷新进度</button>
          </div>
          <RoomPicker
            v-if="showPicker"
            :shops="shops"
            :picks="picks"
            :media="media"
            :frame="frame"
            :busy="busy"
            @pick="setPicks"
            @create="mutate('create', $event)"
          />
          <article v-for="r in rooms" :key="r.code" class="party">
            <div class="row">
              <h3>房间 {{ r.code }}</h3>
              <small>{{ phases[r.phase] }} · {{ r.members.length }} 人</small>
              <button v-if="r.phase === 'ready'" @click="copyCode(r.code)">
                复制房间号
              </button>
            </div>
            <p v-if="r.phase !== 'voting'">
              <span v-for="m in r.members" :key="m.name"
                >{{ m.name }}
                {{
                  r.phase === "voting" ? (m.voted ? "已投" : "待投") : ""
                }}　　
              </span>
            </p>
            <div v-if="r.phase === 'ready'">
              <p v-if="r.budget">我的人均上限 ¥{{ r.budget }} · 投票时可调整</p>
              <p>{{ r.ids.map((i) => shop(i).name).join(" · ") }}</p>
              <button
                v-if="me.uid === r.host"
                class="primary"
                :disabled="r.members.length < 2 || busy"
                @click="mutate('start', { code: r.code })"
              >
                {{ r.members.length < 2 ? "等待朋友加入" : "开始投票" }}</button
              ><span v-else>等待房主开始</span>
            </div>
            <RoomDeck
              v-if="['voting', 'done'].includes(r.phase)"
              :room="r"
              :host="me.uid === r.host"
              :shop="shop"
              :media="media"
              :frame="frame"
              :busy="busy"
              @detail="detail = $event"
              @vote="mutate('vote', $event)"
              @finish="mutate('finish', { code: r.code })"
            />
            <button
              v-if="!r.done && me.uid === r.host"
              @click="removeRoom(r.code)"
            >
              取消房间
            </button>
            <div v-if="r.phase === 'legacy'">
              {{ (r.wins || []).map((i) => shop(i).name).join("、") }}
            </div>
          </article>
        </section>
        <section v-if="page === 'diary'">
          <div class="row">
            <h1>美食足迹</h1>
            <button class="primary" @click="record()">＋ 记一餐</button>
          </div>
          <p>
            共 {{ meals.length }} 次用餐，合计 ¥{{
              spent
            }}。投票不会自动生成消费。
          </p>
          <article v-for="m in meals" :key="m.id">
            <div class="row">
              <h3>{{ shop(m.shop_id).name }}</h3>
              <b>¥{{ m.paid }}</b>
            </div>
            <small
              >{{ String(m.day).slice(0, 10) }}　口味 {{ m.taste }}　性价比
              {{ m.value_score }}　服务 {{ m.service }}</small
            >
            <p>仅自己可见 · {{ m.note || "未写备注" }}</p>
            <p v-if="m.published" class="review-note">
              {{
                { pending: "等待审核", approved: "已公开", rejected: "已退回" }[
                  m.reviewState
                ]
              }}
              · {{ m.published }}
            </p>
            <p v-if="m.reason">退回原因 · {{ m.reason }}</p>
            <button
              v-if="m.published"
              @click="mutate('withdraw', { id: m.id })"
            >
              撤回短评
            </button>
            <form
              v-if="!m.published || m.reviewState === 'rejected'"
              @submit.prevent="
                mutate('publish', { id: m.id, body: drafts[m.id] })
              "
            >
              <input
                required
                maxlength="240"
                placeholder="另写公开短评"
                v-model="drafts[m.id]"
              /><button>
                {{ m.reviewState === "rejected" ? "重新送审" : "提交短评审核" }}
              </button>
              <p>通过后公开短评和评分，私人备注不公开。</p>
            </form>
            <button @click="remove('forget', m.id)">删除记录</button>
          </article>
          <article v-if="!meals.length">
            还没记过用餐。吃完后，记录这次实际花费和感受吧。
          </article>
        </section>
        <section v-if="page === 'stats'">
          <h1>我的食报</h1>
          <p>只统计自己记录的消费，不使用平台参考人均。</p>
          <form class="actions" @submit.prevent="report">
            <input type="date" aria-label="开始日期" v-model="since" />至<input
              type="date"
              aria-label="结束日期"
              v-model="until"
            /><button class="dark">更新食报</button>
          </form>
          <div class="grid">
            <article v-for="(v, k) in metrics" :key="k">
              <small>{{ k }}</small>
              <h2>{{ v }}</h2>
            </article>
          </div>
          <article>
            <h3>我的用餐偏好 · 按次数</h3>
            <p v-if="!bars.length">记下一餐后，这里会展示你常吃的类别。</p>
            <div class="chart" v-for="v in bars" :key="v[0]">
              {{ v[0]
              }}<i :style="{ width: (100 * v[1]) / bars[0][1] + '%' }"></i
              >{{ v[1] }}
            </div>
          </article>
          <article>
            <h3>每月实际花费</h3>
            <p v-if="!stats.n">所选时段没有记录</p>
            <div class="chart" v-for="v in stats.trend" :key="v[0]">
              {{ v[0]
              }}<i :style="{ width: (100 * v[1]) / stats.total + '%' }"></i>¥{{
                v[1]
              }}
            </div>
          </article>
          <article>
            <h3>校区周边参考人均分布</h3>
            <div class="chart" v-for="v in costs" :key="v[0]">
              {{ v[0]
              }}<i :style="{ width: (100 * v[1]) / shops.length + '%' }"></i
              >{{ v[1] }} 家
            </div>
          </article>
        </section>
      </template>
      <ManageFood
        v-if="me.store || (page === 'manage' && me.manager)"
        :owner="me.store"
        :media="media"
        :frame="frame"
        @detail="detail = $event"
        :shops="shops"
        :send="requestFood"
        :refresh="refresh"
        @edit="edit = $event"
        @remove="remove('remove', $event)"
        @tell="tell"
      />
      <p v-else-if="page === 'manage' && me.uid">
        仅管理员可访问。请返回发现美食。
      </p>
      <p class="foot">
        同济嘉定生活圈　 /　 2026 年 12 月采集　 /　 价格和营业提示仅供参考
      </p>
    </main>
    <div v-if="detail || edit || form" class="shade" @click.self="close">
      <article
        role="dialog"
        aria-modal="true"
        class="modal"
        :class="{ dishmodal: detail }"
      >
        <button class="exit" @click="close">关闭 ×</button>
        <div v-if="detail">
          <div class="dishhead">
            <small>{{ cur.kind }}　/　{{ cur.area }}</small>
            <h2>{{ cur.name }}</h2>
            <img
              v-if="cur.cover"
              :src="cur.cover"
              class="store-photo"
              alt="门店照片"
            />
          </div>
          <div v-if="photos(cur)" class="tasting">
            <div class="feature">
              <img
                :src="'/local-cover/' + cur.id"
                :alt="cur.dishes[chosen]"
                :style="frame(cur, chosen)"
                @error="delete covers[cur.id]"
              />
            </div>
            <div class="tasteinfo">
              <small>店内推荐菜　{{ chosen + 1 }} / 3</small>
              <h3>{{ cur.dishes[chosen] }}</h3>
              <b v-if="media(cur)[3][chosen]">{{ media(cur)[3][chosen] }}</b>
              <p>大众点评 · 2026 年 12 月采集<br />推荐人数不代表销量</p>
            </div>
          </div>
          <div v-if="photos(cur)" class="dishstrip">
            <button
              v-for="(name, i) in cur.dishes"
              :key="i"
              :aria-pressed="chosen === i"
              @click="chosen = i"
            >
              <div class="mini">
                <img
                  :src="'/local-cover/' + cur.id"
                  alt=""
                  :style="frame(cur, i)"
                />
              </div>
              {{ name }}
            </button>
          </div>
          <div v-else-if="media(cur)" class="feature single">
            <img
              :src="'/local-cover/' + cur.id"
              :style="frame(cur, 0)"
              alt="门店页面配图"
            />
          </div>
          <div class="ja-prices" v-if="menu.length">
            <h3>
              {{
                menu.every((m) => m.origin === "搜索候选")
                  ? "搜索页菜品线索"
                  : "店内菜品"
              }}
            </h3>
            <div class="row" v-for="(x, j) in menu" :key="x.pos">
              <img v-if="x.photo" :src="x.photo" :alt="x.name" />
              <div>
                <strong>{{ x.name }}</strong
                ><small>{{ x.origin }}</small>
              </div>
              <b>{{
                x.price
                  ? "¥" + Number(x.price).toFixed(2) + " / " + x.unit
                  : "单价待核"
              }}</b>
            </div>
          </div>
          <div class="facts">
            <div class="row">
              <b class="price">{{ price(cur) }}</b
              ><a v-if="cur.src" :href="cur.src" target="_blank" rel="noopener"
                >大众点评来源 ↗</a
              >
            </div>
            <p>{{ cur.addr || "详细地址待核实" }}</p>
            <p>营业时间　{{ cur.hours || "待核实" }}</p>
            <small>参考人均与菜品单价分开记录，实际售价以门店为准。</small>
          </div>
          <div class="actions" v-if="!me.store">
            <button class="primary" @click="record(detail)">
              吃过了 · 记一餐</button
            ><button @click="toggle(detail)">
              {{ picks.includes(detail) ? "移出选餐" : "加入选餐" }}
            </button>
          </div>
          <h3>校园评价</h3>
          <p>
            {{
              cur.samples
                ? "综合 " + cur.score + " / 5　共 " + cur.samples + " 次"
                : "暂无公开评价"
            }}
          </p>
          <div v-for="(v, k) in reviews" :key="k">
            <small
              >口味 {{ v.taste }}　性价比 {{ v.value }}　服务
              {{ v.service }}</small
            >
            <p>{{ v.note }}</p>
            <p v-if="v.reply"><b>商家回复</b>　{{ v.reply }}</p>
          </div>
        </div>
        <form v-if="form" @submit.prevent="mutate('meal', form)">
          <h2>记一餐</h2>
          <label
            >餐厅<select v-model="form.id" required>
              <option v-for="s in shops" :key="s.id" :value="s.id">
                {{ s.name }}
              </option>
            </select></label
          >
          <label
            >用餐日期<input
              type="date"
              v-model="form.day"
              required
              :max="today"
          /></label>
          <label
            >个人实付（元）<input
              type="number"
              v-model="form.paid"
              min="0.01"
              step="0.01"
              max="9999999"
              required
          /></label>
          <label v-for="(v, k) in ratings" :key="k"
            >{{ v
            }}<select v-model="form[k]" required>
              <option disabled value="">请选择</option>
              <option v-for="n in 5" :key="n" :value="n">{{ n }} 分</option>
            </select></label
          >
          <label
            >私人备注（可留空）<input maxlength="240" v-model="form.note"
          /></label>
          <p>仅自己可见。可在足迹中另写公开短评并分享评分。</p>
          <button class="primary">保存足迹</button>
        </form>
        <form v-if="edit" @submit.prevent="mutate('save', edit)">
          <h2>维护门店</h2>
          <label v-for="(v, k) in fields" :key="k"
            >{{ v
            }}<input
              v-model="edit[k]"
              :required="!['hours', 'addr'].includes(k)"
              :type="k === 'price' ? 'number' : 'text'"
              min="0.01"
              step="0.01" /></label
          ><button class="primary">保存门店</button>
        </form>
      </article>
    </div>
  </div>
</template>
<script>
import Admission from "./Admission.vue";
import ManageFood from "./ManageFood.vue";
import RoomPicker from "./RoomPicker.vue";
import RoomDeck from "./RoomDeck.vue";
import { api } from "../services/food";
import KPicker from "@kesplus/design-components/lib/stories/materials/business/select/select-picker.vue.js";
const localDemo = import.meta.env.MODE === "demo";
async function send(b) {
  if (!localDemo) return api("action", { payload: JSON.stringify(b) });
  const r = await fetch("/action", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ actor: sessionStorage.actor || "demo_zhang", b }),
  });
  const data = await r.json();
  if (!r.ok) throw Error(data.msg);
  return data;
}
export default {
  components: { RoomPicker, KPicker, RoomDeck, ManageFood, Admission },
  provide() {
    return {
      [Symbol.for("KRequest")]: {
        get: async () => {
          try {
            return await send({ op: "categories" });
          } catch (e) {
            this.tell(e.message);
            return [];
          }
        },
      },
    };
  },
  watch: {
    q: "scheduleSearch",
    kind: "scheduleSearch",
    lo: "scheduleSearch",
    hi: "scheduleSearch",
    async detail(id) {
      if (!id) this.chosen = 0;
      this.reviews = [];
      this.menu = [];
      if (id)
        try {
          const [d, menu] = await Promise.all([
            send({ op: "reviews", id }),
            send({ op: "menu", id }),
          ]);
          if (this.detail === id) this.menu = menu.items;
          if (this.detail === id) this.reviews = d.items;
        } catch (e) {
          this.tell(e.message);
        }
    },
  },
  props: { initial: { default: "explore" } },
  data() {
    return {
      covers: {},
      history: {},
      chosen: 0,
      pickerOptions: {
        url: "categories",
        method: "get",
        label: "name",
        value: "name",
        params: [],
      },
      pickerRev: 0,
      more: false,
      searchRev: 0,

      phases: {
        ready: "组队中",
        voting: "投票中",
        done: "已结束",
        cancelled: "已取消",
        legacy: "历史记录",
      },
      stats: {},
      since: "",
      until: "",
      recent: false,

      drafts: {},
      rev: 0,
      demo: localDemo,
      page: this.initial,
      personal: {
        stars: "我的收藏",
        diary: "用餐与评价",
        stats: "个人食报",
        apply: "商家入驻",
      },
      me: {},
      shops: [],
      rooms: [],
      meals: [],
      reviews: [],
      menu: [],
      q: "",
      kind: "",
      lo: "",
      hi: "",
      area: "全部",
      ids: null,
      limit: 12,
      picks: [],
      detail: null,
      code: "",
      choosing: null,

      form: null,
      edit: null,
      filter: "",
      msg: "",
      busy: false,
      ratings: { taste: "口味", value_score: "性价比", service: "服务" },
      fields: {
        name: "店名",
        kind: "分类",
        price: "参考人均",
        area: "商圈",
        addr: "地址",
        hours: "营业提示",
      },
    };
  },
  computed: {
    showPicker() {
      return (
        !this.rooms.length ||
        (this.choosing ??
          (this.picks.length > 0 || !this.rooms.some((r) => !r.done)))
      );
    },
    today() {
      return new Date().toLocaleDateString("sv-SE");
    },
    tabs() {
      if (this.me.store) return { manage: "我的门店" };
      if (this.me.manager) return { manage: "平台管理" };
      return { explore: "发现美食", room: "一起吃", mine: "我的" };
    },
    advanced() {
      return (
        Number(this.recent) +
        Number(this.lo !== "" || this.hi !== "") +
        Number(this.area !== "全部")
      );
    },
    kinds() {
      return [...new Set(this.shops.map((x) => x.kind))].sort((a, b) =>
        a.localeCompare(b, "zh"),
      );
    },
    zones() {
      return ["全部", ...new Set(this.shops.map((x) => x.area))];
    },
    visible() {
      return this.shops.filter(
        (x) =>
          (this.page !== "stars" || x.fav) &&
          (!this.ids || this.ids.includes(x.id)) &&
          (this.area === "全部" || x.area === this.area),
      );
    },
    cur() {
      return this.shop(this.detail);
    },
    spent() {
      return this.meals.reduce((a, m) => a + Number(m.paid), 0).toFixed(2);
    },
    metrics() {
      const s = this.stats;
      return {
        探索店铺: s.stores,
        用餐次数: s.n,
        累计实付: "¥" + (s.total || 0),
        次均: s.avg ? "¥" + s.avg : "—",
        常去店铺: s.topShop || "—",
      };
    },
    bars() {
      return this.stats.bars || [];
    },
    costs() {
      return Object.entries({
        "低于 20 元": (p) => p && p < 20,
        "20 至 39.99": (p) => p >= 20 && p < 40,
        "40 至 69.99": (p) => p >= 40 && p < 70,
        "70 元起": (p) => p >= 70,
        待核实: (p) => !p,
      }).map(([k, f]) => [k, this.shops.filter((x) => f(x.price)).length]);
    },
  },
  mounted() {
    fetch("/local-covers")
      .then((r) => r.json())
      .then((d) => {
        this.covers = d;
      })
      .catch(() => {});
    if (this.demo) {
      this.route = () => {
        this.choosing = null;
        this.page = location.hash.slice(1) || "explore";
        this.close();
        this.reset();
        window.scrollTo(0, 0);
        this.refresh();
      };
      window.onhashchange = this.route;
      this.route();
    } else {
      this.picks = JSON.parse(sessionStorage.jiaPicks || "[]");
      this.refresh();
    }
    this.timer = setInterval(() => {
      if (this.page === "room" && !this.busy) this.poll();
    }, 5000);
  },
  beforeUnmount() {
    clearInterval(this.timer);
    clearTimeout(this.searchTimer);
  },
  methods: {
    requestFood(data) {
      return send(data);
    },
    media(s) {
      const m = this.covers[s.id];
      return m &&
        m[1] === s.src &&
        (!m[2].length || JSON.stringify(m[2]) === JSON.stringify(s.dishes))
        ? m
        : null;
    },
    photos(s) {
      return this.media(s)?.[2].length === 3;
    },
    frame(s, i) {
      const data = this.media(s),
        thumb = this.photos(s),
        w = thumb ? 122 : 400;
      return {
        width: 128000 / w + "%",
        marginLeft: (-(thumb ? 170 + i * 138 : 660) * 100) / w + "%",
        marginTop: (-(data[0] + (thumb ? 3 : 0)) * 100) / w + "%",
      };
    },
    showDish(s, i) {
      this.chosen = i;
      this.detail = s.id;
    },
    go(k) {
      if (this.me.store || this.me.manager) k = "manage";
      if (this.demo) location.hash = k;
      else this.$router.push("/jiashi/" + k);
    },
    switchUser(x) {
      sessionStorage.removeItem("jiaPicks");
      sessionStorage.actor = x;
      history.replaceState(null, "", location.pathname);
      location.reload();
    },
    tell(m) {
      this.msg = m;
      clearTimeout(this.t);
      this.t = setTimeout(() => (this.msg = ""), 4000);
    },
    async refresh() {
      const v = ++this.rev;
      try {
        const r = await send({ op: "read" });
        if (v === this.rev) {
          Object.assign(this, r);
          // Remember the collapsed picker when a live room becomes a result.
          if (
            this.page === "room" &&
            this.choosing === null &&
            !this.picks.length &&
            this.rooms.some((room) => !room.done)
          )
            this.choosing = false;
          if (r.me.store || r.me.manager) this.page = "manage";
          else if (
            ![
              ...Object.keys(this.tabs),
              ...Object.keys(this.personal),
            ].includes(this.page)
          )
            this.page = "explore";
          if (this.page === "stats") await this.report();
          this.picks = this.picks.filter((i) =>
            this.shops.some((s) => s.id === i),
          );
        }
      } catch (e) {
        this.tell(e.message);
      }
    },
    scheduleSearch() {
      this.searchRev++;
      clearTimeout(this.searchTimer);
      if (
        !this.q &&
        !this.kind &&
        !this.recent &&
        this.lo === "" &&
        this.hi === ""
      ) {
        this.ids = null;
        return;
      }
      this.searchTimer = setTimeout(() => this.search(), 250);
    },
    async search() {
      clearTimeout(this.searchTimer);
      const rev = ++this.searchRev;
      if (this.lo !== "" && this.hi !== "" && +this.lo > +this.hi)
        return this.tell("最低人均不能超过最高人均");
      try {
        const ids = (
          await send({
            op: "search",
            recent: this.recent,
            q: this.q,
            kind: this.kind || "",
            lo: this.lo === "" ? null : +this.lo,
            hi: this.hi === "" ? null : +this.hi,
          })
        ).ids;
        if (rev !== this.searchRev) return;
        this.ids = ids;
        this.limit = 12;
      } catch (e) {
        this.tell(e.message);
      }
    },
    reset() {
      this.searchRev++;
      clearTimeout(this.searchTimer);
      this.more = false;
      this.pickerRev++;
      this.recent = false;
      this.ids = null;
      this.limit = 12;
      this.q = this.kind = this.lo = this.hi = "";
      this.area = "全部";
    },
    close() {
      this.edit = this.form = this.detail = null;
    },
    shop(i) {
      return this.shops.find((x) => x.id === i) || { name: this.history?.[i] };
    },
    price(s) {
      return s.price ? "人均 ¥" + s.price : "价格待核实";
    },
    randomPick() {
      if (!this.visible.length) return this.tell("没有符合条件的店");
      this.detail =
        this.visible[Math.floor(Math.random() * this.visible.length)].id;
    },
    async copyCode(code) {
      try {
        await navigator.clipboard.writeText(code);
        this.tell("房间号已复制");
      } catch {
        this.tell("请手动复制房间号 " + code);
      }
    },
    setPicks(ids) {
      this.picks = ids;
      sessionStorage.jiaPicks = JSON.stringify(ids);
    },
    toggle(i) {
      if (this.picks.includes(i))
        this.picks = this.picks.filter((x) => x !== i);
      else if (this.picks.length < 8) this.picks.push(i);
      else this.tell("最多选择 8 家");
      sessionStorage.jiaPicks = JSON.stringify(this.picks);
    },
    async poll() {
      const rev = this.rev;
      try {
        const data = await send({ op: "rooms" });
        if (rev === this.rev && !this.busy) this.rooms = data.rooms;
      } catch (e) {
        this.tell(e.message);
      }
    },
    async report() {
      try {
        this.stats = await send({
          op: "report",
          from: this.since,
          to: this.until,
        });
      } catch (e) {
        this.tell(e.message);
      }
    },
    removeRoom(code) {
      if (confirm("确认取消房间？")) this.mutate("cancel", { code });
    },
    record(id) {
      this.detail = null;
      this.form = {
        id: id || "",
        day: this.today,
        paid: "",
        taste: "",
        value_score: "",
        service: "",
        note: "",
      };
    },
    remove(op, id) {
      if (window.confirm("确定删除这条记录？")) this.mutate(op, { id });
    },
    async mutate(op, b) {
      if (this.busy) return;
      this.busy = true;
      try {
        const r = await send({ ...b, op });
        this.close();
        if (["create", "join", "finish"].includes(op)) this.choosing = false;
        if (op === "create") {
          this.picks = [];
          sessionStorage.removeItem("jiaPicks");
        }
        if (op === "publish" || op === "withdraw") delete this.drafts[b.id];
        if (op === "join") this.code = "";

        await this.refresh();
        if (op === "meal" && this.page !== "diary") this.go("diary");
        if (["start", "finish", "vote"].includes(op)) this.msg = "";
        else this.tell(op === "create" ? "房间号 " + r.code : "已保存");
      } catch (e) {
        this.tell(e.message);
      } finally {
        this.busy = false;
      }
    },
  },
};
</script>
<style>
.eat .role-name {
  margin-right: auto;
  border-left: 1px solid #ddd8cc;
  padding-left: 14px;
  margin-left: 6px;
  color: #606b62;
  font-size: 14px;
}
.eat .filters {
  margin-bottom: 20px;
}
.eat .extras {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 9px;
  width: 100%;
  padding: 12px 0 0;
}
@media (max-width: 620px) {
  .eat .filters input[type="search"] {
    flex-basis: 100%;
  }
  .eat .filters .kp {
    flex: 1;
    min-width: 110px;
  }
  .eat .extras input[type="number"] {
    max-width: 32%;
  }
  .eat .role-name {
    font-size: 12px;
    padding-left: 7px;
    margin: 0 auto 0 0;
  }
}

.eat .foodpic {
  display: grid;
  grid-template-columns: 1.83fr 1fr;
  grid-template-rows: 1fr 1fr;
  aspect-ratio: 3.22;
  gap: 4px;
  margin: -9px -9px 16px;
  overflow: hidden;
  border-radius: 14px;
  background: white;
}
.eat .foodpic.solo {
  display: block;
  aspect-ratio: 2.62;
}
.eat button.plate,
.eat .feature,
.eat .mini {
  position: relative;
  display: block;
  overflow: hidden;
  min-width: 0;
  min-height: 0;
  border: 0;
  border-radius: 0;
  padding: 0;
  background: #faeadb;
  width: 100%;
  height: 100%;
}
.eat .plate:first-child {
  grid-row: span 2;
}
.eat .plate img,
.eat .feature img,
.eat .mini img {
  position: absolute;
  top: 0;
  left: 0;
  display: block;
  max-width: none !important;
  height: auto;
  pointer-events: none;
}
.eat .plate span {
  position: absolute;
  bottom: 0;
  left: 0;
  width: 100%;
  padding: 24px 10px 8px;
  background: linear-gradient(transparent, #20150ac9);
  color: white;
  font-weight: 600;
  text-align: left;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
  font-size: 14px;
}
.eat button.plate:hover {
  filter: brightness(1.1);
}
.eat .dishlinks {
  display: flex;
  gap: 5px;
  flex-wrap: wrap;
  margin: 12px 0 16px;
}
.eat .dishlinks button {
  font-size: 12px;
  background: #faf5ed;
  border: 0;
  padding: 5px 8px;
  color: #75523b;
  border-radius: 7px;
  font-weight: 500;
}
.eat .dishlinks button:hover {
  background: #f9e2ce;
}
.eat article.modal.dishmodal {
  width: min(560px, 94vw);
  padding: 23px;
  overscroll-behavior: contain;
}
.eat .dishhead {
  margin-right: 80px;
}
.eat .dishhead h2 {
  font-size: 22px;
  margin: 7px 0 17px;
  line-height: 1.4;
}
.eat .tasting {
  display: grid;
  grid-template-columns: 48% 1fr;
  background: #fff3df;
  border-radius: 14px;
  overflow: hidden;
}
.eat .feature {
  aspect-ratio: 2.05;
  height: auto;
  align-self: center;
  border-radius: 12px;
}
.eat .feature.single {
  margin: 10px 0;
}
.eat .tasteinfo {
  align-self: center;
  padding: 14px;
}
.eat .tasteinfo h3 {
  margin: 5px 0;
  font-size: 20px;
  line-height: 1.3;
}
.eat .tasteinfo b {
  font-size: 13px;
  color: #aa3a12;
}
.eat .tasteinfo p {
  margin: 6px 0 0;
  line-height: 1.5;
  font-size: 11px;
}
.eat .dishstrip {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 8px;
  margin: 12px 0 18px;
}
.eat .dishstrip button {
  padding: 4px 4px 8px;
  font-size: 13px;
  overflow-wrap: anywhere;
  align-content: start;
}
.eat .dishstrip button[aria-pressed="true"] {
  border-color: #d34a1b;
  color: #ac3410;
  background: #fff7ef;
}
.eat .mini {
  aspect-ratio: 2.05;
  height: auto;
  border-radius: 8px;
  margin-bottom: 6px;
}
.eat .facts {
  border-block: 1px solid #eee6da;
  padding: 12px 0;
  margin-bottom: 12px;
}
.eat .facts p {
  margin: 6px 0;
  font-size: 14px;
}
.eat .facts a {
  font-size: 13px;
}
@media (max-width: 550px) {
  .eat article.modal.dishmodal {
    padding: 15px;
  }
  .eat .dishhead h2 {
    font-size: 18px;
  }
  .eat .tasteinfo {
    padding: 9px;
  }
  .eat .tasteinfo h3 {
    font-size: 16px;
  }
  .eat .tasteinfo small {
    font-size: 11px;
  }
  .eat .dishstrip button {
    font-size: 12px;
  }
  .eat .tasteinfo p {
    font-size: 10px;
  }
  .eat .dishstrip {
    gap: 5px;
  }
  .eat .foodpic {
    margin: -4px -4px 12px;
  }
}
.eat .kp {
  width: 165px;
}
.eat .kp .el-select__wrapper {
  box-shadow: 0 0 0 1px #deded4;
  border-radius: 12px;
  min-height: 42px;
}
.eat .kp input.el-select__input {
  border: 0;
  padding: 0;
  background: none;
}
.eat .actions {
  flex-wrap: wrap;
}
@media (max-width: 620px) {
  .eat .kp {
    width: 41%;
  }
  .eat .result {
    flex-wrap: wrap;
  }
}

.eat {
  --ink: #252e29;
  --paper: #faf8f2;
  --orange: #c8441c;
  background: var(--paper);
  min-height: 100vh;
  color: var(--ink);
  font:
    15px/1.55 "Noto Sans CJK SC",
    "Microsoft Yahei",
    sans-serif;
  text-align: left;
}
.eat * {
  box-sizing: border-box;
}
.eat header {
  background: white;
  border-bottom: 1px solid #eceae5;
}
.eat .bar,
.eat main {
  width: min(1100px, 93%);
  margin: auto;
}
.eat .bar,
.eat .row,
.eat .actions,
.eat .brand,
.eat nav,
.eat .filters,
.eat .chips {
  display: flex;
  align-items: center;
  gap: 9px;
  flex-wrap: wrap;
}
.eat .bar,
.eat .row {
  justify-content: space-between;
}
.eat .bar {
  padding: 15px 0;
}
.eat .brand {
  color: #253a2b;
  font-size: 23px;
  font-weight: 900;
  letter-spacing: 1px;
  text-decoration: none;
}
.eat .brand span {
  background: var(--orange);
  color: white;
  font-size: 19px;
  border-radius: 10px;
  padding: 4px 9px;
  transform: rotate(-7deg);
}
.eat a,
.eat button,
.eat h3 {
  cursor: pointer;
}
.eat a {
  color: var(--orange);
}
.eat button,
.eat input,
.eat select {
  border: 1px solid #deded4;
  background: white;
  border-radius: 12px;
  padding: 10px 14px;
  color: var(--ink);
  font: inherit;
  font-size: 14px;
  max-width: 100%;
}
.eat button {
  font-weight: 600;
  transition: background 0.16s;
  line-height: 1.45;
}
.eat button:hover {
  border-color: var(--orange);
  color: var(--orange);
}
.eat button:disabled {
  opacity: 0.5;
  cursor: default;
}
.eat nav button,
.eat .chips button,
.eat button.heart {
  background: transparent;
  border-color: transparent;
}
.eat button.on,
.eat button.selected,
.eat .tag {
  color: #a43211;
  background: #ffeadb;
  border-color: transparent;
}
.eat button.primary,
.eat button.dark {
  background: var(--orange);
  color: white;
  padding: 11px 19px;
  border: 0;
}
.eat button.dark {
  background: var(--ink);
}
.eat button.primary:hover,
.eat button.dark:hover {
  background: #833410;
}
.eat main {
  padding: 26px 0 80px;
}
.eat h1,
.eat h2,
.eat h3 {
  font-weight: 800;
  line-height: 1.32;
  margin: 14px 0;
}
.eat h1 {
  font-size: clamp(30px, 4vw, 46px);
  letter-spacing: -1px;
}
.eat h2 {
  font-size: 25px;
  margin-top: 26px;
}
.eat h3 {
  font-size: 18px;
}
.eat small,
.eat p,
.eat .foot {
  color: #636b64;
  font-size: 14px;
}
.eat p {
  margin: 12px 0 18px;
}
.eat .hero {
  background: #ffe6b7;
  position: relative;
  border-radius: 25px;
  padding: 30px 4%;
  overflow: hidden;
}
.eat .hero > div {
  position: relative;
  z-index: 1;
}
.eat .hero svg {
  width: 43%;
  position: absolute;
  right: 3%;
  height: 98%;
  top: 2%;
}
.eat .hero small {
  color: #914015;
  font-size: 13px;
  font-weight: bold;
  letter-spacing: 2px;
}
.eat .filters input:first-child {
  flex: 1;
  min-width: 180px;
}
.eat .filters input[type="number"] {
  width: 112px;
}
.eat .filters select {
  width: 165px;
}
.eat .chips {
  margin: 14px 0 18px;
  gap: 2px;
}
.eat .chips button {
  padding: 7px 12px;
}
.eat .grid,
.eat .split {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 16px;
  margin-bottom: 18px;
}
.eat .split {
  grid-template-columns: repeat(2, minmax(0, 1fr));
}
.eat article {
  background: #fff;
  border-radius: 19px;
  border: 1px solid #e9e6dc;
  padding: 21px;
  margin: 0 0 14px;
  overflow-wrap: anywhere;
}
.eat .grid article,
.eat .split article {
  margin: 0;
}
.eat .grid article {
  display: flex;
  flex-direction: column;
}
.eat .grid article > .row:last-child {
  margin-top: auto;
  border-top: 1px solid #f1eee7;
  padding-top: 13px;
}
.eat .tag {
  font-size: 13px;
  padding: 4px 10px;
  border-radius: 8px;
}
.eat button.heart {
  color: #c8441c;
  font-size: 24px;
  padding: 0 5px;
}
.eat .price {
  color: #ba431e;
}
.eat .float,
.eat .toast {
  position: fixed;
  bottom: 28px;
  right: 5%;
  box-shadow: 0 5px 20px #0002;
  z-index: 8;
}
.eat .toast {
  right: 50%;
  transform: translateX(50%);
  background: #263c32;
  color: white;
  padding: 13px 20px;
  border-radius: 14px;
  z-index: 1001;
  max-width: 90%;
  width: max-content;
}
.eat .shade {
  position: fixed;
  inset: 0;
  z-index: 999;
  background: #172a235c;
  display: grid;
  place-items: center;
}
.eat article.modal {
  width: min(490px, 94vw);
  max-height: 90vh;
  overflow: auto;
  padding: 26px;
}
.eat .exit {
  float: right;
}
.eat label {
  display: block;
  margin: 10px 0;
}
.eat label input,
.eat label select {
  display: block;
  width: 100%;
  margin-top: 4px;
}
.eat .actions {
  margin: 18px 0 2px;
}
.eat .listing {
  border-bottom: 1px solid #e2ded4;
  padding: 10px 0;
}
.eat .listing b {
  flex: 1;
}
.eat .chart {
  display: grid;
  grid-template-columns: 110px 1fr 56px;
  align-items: center;
  gap: 10px;
  margin: 12px 0;
}
.eat .chart i {
  height: 13px;
  background: #ed864e;
  border-radius: 5px;
}
.eat .foot {
  text-align: center;
  margin: 40px 0;
}
@media (max-width: 840px) {
  .eat .grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
  .eat nav {
    order: 3;
    width: 100%;
    gap: 1px;
  }
  .eat nav button {
    padding: 8px;
  }
  .eat .hero svg {
    right: -5%;
    width: 38%;
  }
  .eat .split {
    display: block;
  }
  .eat .split article {
    margin: 10px 0;
  }
}
@media (max-width: 600px) {
  .eat .grid {
    grid-template-columns: 1fr;
  }
  .eat .hero svg {
    width: 120px;
    top: -8px;
    right: -14px;
    height: 105px;
  }
  .eat .hero h1 {
    font-size: 26px;
  }
  .eat .hero {
    padding: 20px 14px;
  }
  .eat .filters input[type="search"] {
    flex: 1 0 100%;
  }
  .eat .filters .kp select {
    width: 100%;
  }
  .eat .filters input[type="number"] {
    width: 25%;
    padding: 9px;
  }
  .eat .filters button {
    padding: 10px;
  }
  .eat .chips {
    flex-wrap: wrap;
    overflow: visible;
  }
  .eat .chips button {
    white-space: nowrap;
  }
  .eat .bar nav {
    flex-wrap: nowrap;
    overflow: auto;
  }
  .eat .bar nav button {
    white-space: nowrap;
  }
  .eat .bar {
    padding: 10px 0;
  }
  .eat main {
    padding-top: 14px;
  }
}
.eat .room-head,
.eat .room-tools {
  margin-bottom: 18px;
}
.eat .room-head h1 {
  margin: 0;
}
.eat .join-code {
  display: flex;
  align-items: center;
  gap: 8px;
  margin: 0;
}
.eat .join-code input {
  margin: 0;
  width: 156px;
  font-variant-numeric: tabular-nums;
}
@media (max-width: 600px) {
  .eat .room-head h1 {
    font-size: 27px;
  }
  .eat .join-code input {
    width: 122px;
    padding: 8px;
  }
  .eat .join-code button {
    padding: 8px;
  }
}
.eat .party > p {
  margin: 0 0 12px;
}
.eat .party > button:last-child {
  font-size: 12px;
  background: none;
  border: none;
  color: #786f64;
  margin-top: 10px;
  padding: 5px;
}
.eat .party > .row > h3 {
  margin: 0;
}
@media (max-width: 620px) {
  .eat article.party {
    padding: 12px;
  }
}
.eat .ja-prices .row {
  padding: 9px 0;
  border-top: 1px solid #efe9e0;
  gap: 10px;
  font-size: 14px;
}
.eat .ja-prices .row div {
  flex: 1;
  min-width: 0;
}
.eat .ja-prices small {
  display: block;
  margin-top: 3px;
}
.eat .ja-prices img {
  width: 78px;
  height: 58px;
  border-radius: 10px;
  object-fit: cover;
}
.eat .ja-prices b {
  color: #ac4017;
  white-space: nowrap;
}
.eat .review-note {
  background: #faf2de;
  padding: 12px;
  border-radius: 10px;
}
</style>

<style>
.eat button.store-cover {
  padding: 0;
  width: 100%;
  overflow: hidden;
  margin-bottom: 12px;
}
.eat .store-cover img,
.eat .store-photo {
  display: block;
  width: 100%;
  max-height: 220px;
  aspect-ratio: 2.6;
  object-fit: cover;
  border-radius: 12px;
}
.eat .profile {
  max-width: 740px;
  margin: 40px auto;
}
.eat .profile button {
  width: 100%;
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin: 12px 0;
  padding: 22px;
  background: white;
  border: 1px solid #e8e2d7;
  border-radius: 16px;
}
.eat .profile button:hover {
  border-color: var(--orange);
}
.eat .profile span {
  color: #72685c;
  font-size: 13px;
}
@media (max-width: 560px) {
  .eat .profile h1 {
    font-size: 23px;
  }
  .eat .profile button {
    padding: 16px 12px;
  }
}
</style>
