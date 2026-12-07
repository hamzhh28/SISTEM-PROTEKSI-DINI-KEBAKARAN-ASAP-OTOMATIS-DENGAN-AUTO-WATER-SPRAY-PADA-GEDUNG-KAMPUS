require("dotenv").config();

const fs = require("fs");
const https = require("https");
const dgram = require("dgram");
const express = require("express");
const cors = require("cors");
const mqtt = require("mqtt");
const { createClient } = require("@supabase/supabase-js");

// Konfigurasi Express
const app = express();
app.set("trust proxy", 1);
app.disable("x-powered-by");

const allowedOrigins = String(process.env.CORS_ORIGINS || "")
  .split(",")
  .map((value) => value.trim())
  .filter(Boolean);

function isAllowedOrigin(origin) {
  if (!origin) return true;
  if (allowedOrigins.includes(origin)) return true;

  if (process.env.NODE_ENV !== "production") {
    return /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin);
  }

  return false;
}

app.use(cors({
  origin(origin, callback) {
    callback(null, isAllowedOrigin(origin));
  },
  methods: ["GET", "POST", "PUT", "DELETE", "OPTIONS"],
  allowedHeaders: ["Content-Type", "Authorization"]
}));

app.use(express.json({ limit: "32kb" }));

app.use((req, res, next) => {
  res.setHeader("X-Content-Type-Options", "nosniff");
  res.setHeader("X-Frame-Options", "DENY");
  res.setHeader("Referrer-Policy", "no-referrer");
  res.setHeader("Cache-Control", "no-store");

  const forwardedProto = String(req.headers["x-forwarded-proto"] || "");

  if (req.secure || forwardedProto === "https") {
    res.setHeader(
      "Strict-Transport-Security",
      "max-age=31536000; includeSubDomains"
    );
  }

  next();
});

// Konfigurasi Supabase
const supabase = createClient(
  process.env.SUPABASE_URL,
  process.env.SUPABASE_SECRET_KEY,
  {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
      detectSessionInUrl: false
    }
  }
);

// Identitas Node dan Topic MQTT
const NODE_ID = "NODE-01";
const ZONE_ID = "Z01";

const TOPIC_BERKALA = "proteksi/Z01/NODE-01/berkala";
const TOPIC_PERINGATAN = "proteksi/Z01/NODE-01/peringatan";
const TOPIC_STATUS = "proteksi/Z01/NODE-01/status";
const TOPIC_SERIAL = "proteksi/Z01/NODE-01/serial";
const TOPIC_ALL = "proteksi/Z01/NODE-01/#";

// Penyimpanan Data Sementara
let latestReading = null;
let latestStatus = null;
let warnings = [];

// Status Koneksi Terakhir
let lastConnectionStatus = null;

// Konfigurasi EMQX Cloud
const mqttClient = mqtt.connect({
  host: process.env.MQTT_HOST,
  port: Number(process.env.MQTT_PORT),
  protocol: "mqtts",
  username: process.env.MQTT_USERNAME,
  password: process.env.MQTT_PASSWORD,
  clientId: "NODEZONE-01",
  keepalive: 10,
  reconnectPeriod: 2000
});

// Konfigurasi Waktu WIB
const WIB_OFFSET_MS = 7 * 60 * 60 * 1000;

function pad2(value) {
  return String(value).padStart(2, "0");
}

function pad3(value) {
  return String(value).padStart(3, "0");
}

// Format timestamp tanpa timezone untuk kolom timestamp Supabase
function formatTimestamp(date) {
  return (
    `${date.getUTCFullYear()}-` +
    `${pad2(date.getUTCMonth() + 1)}-` +
    `${pad2(date.getUTCDate())}T` +
    `${pad2(date.getUTCHours())}:` +
    `${pad2(date.getUTCMinutes())}:` +
    `${pad2(date.getUTCSeconds())}.` +
    `${pad3(date.getUTCMilliseconds())}`
  );
}

// Mengubah suatu waktu menjadi jam WIB
function toWIBTimestamp(value = new Date()) {
  let date;

  if (value instanceof Date) {
    date = value;
  } else {
    date = new Date(value);
  }

  if (Number.isNaN(date.getTime())) {
    date = new Date();
  }

  const wibDate = new Date(
    date.getTime() + WIB_OFFSET_MS
  );

  return formatTimestamp(wibDate);
}

// Membuat representasi kalender WIB untuk perhitungan riwayat
function getWIBNow() {
  return new Date(
    Date.now() + WIB_OFFSET_MS
  );
}

function createWIBDate(
  year,
  month,
  day,
  hour = 0,
  minute = 0,
  second = 0,
  millisecond = 0
) {
  return new Date(
    Date.UTC(
      year,
      month,
      day,
      hour,
      minute,
      second,
      millisecond
    )
  );
}

// Membaca timestamp WIB dari database
function parseWIBTimestamp(value) {
  if (!value) return null;

  const match = String(value).match(
    /^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2}):(\d{2})(?:\.(\d+))?/
  );

  if (!match) return null;

  const milliseconds = Number(
    String(match[7] || "0")
      .padEnd(3, "0")
      .slice(0, 3)
  );

  return createWIBDate(
    Number(match[1]),
    Number(match[2]) - 1,
    Number(match[3]),
    Number(match[4]),
    Number(match[5]),
    Number(match[6]),
    milliseconds
  );
}

// Menyesuaikan timestamp jika waktu node belum tersinkron
function normalizeTimestamp(data) {
  const timestamp = Date.parse(data?.timestamp);

  if (Number.isFinite(timestamp)) {
    return data;
  }

  console.log(
    "Timestamp node belum sinkron, menggunakan waktu server"
  );

  return {
    ...data,
    timestamp: new Date().toISOString()
  };
}

// Validasi Payload MQTT
function validateSensorData(data) {
  const validConditions = new Set([
    "AMAN",
    "WASPADA",
    "BAHAYA"
  ]);

  const timestamp = Date.parse(data?.timestamp);

  return (
    data &&
    data.node_id === NODE_ID &&
    data.zone_id === ZONE_ID &&
    Number.isFinite(timestamp) &&
    Number.isFinite(Number(data.smoke_value)) &&
    Number.isFinite(Number(data.temperature)) &&
    typeof data.flame_detected === "boolean" &&
    validConditions.has(
      String(data.condition || "").toUpperCase()
    ) &&
    typeof data.alarm_active === "boolean" &&
    typeof data.relay_cutoff === "boolean" &&
    typeof data.water_spray_active === "boolean"
  );
}

// Menyimpan Data Sensor
async function saveSensorReading(data) {
  const { error } = await supabase
    .from("sensor_reading")
    .insert({
      node_id: data.node_id,

      // Disimpan langsung dalam WIB
      timestamp: toWIBTimestamp(data.timestamp),

      smoke_value: data.smoke_value,
      temperature: data.temperature,
      flame_status: data.flame_detected,
      condition_status: data.condition,
      alarm_status: data.alarm_active,
      relay_status: data.relay_cutoff,
      water_spray_status: data.water_spray_active
    });

  if (error) {
    console.log("Data sensor gagal disimpan");
  } else {
    console.log("Data sensor berhasil disimpan");
  }

  console.log();
}

// Menyimpan Status Koneksi Node
async function saveConnectionStatus(status) {
  const { error } = await supabase
    .from("node_status")
    .insert({
      node_id: NODE_ID,
      location_name: "Lab STI 801",
      connection_status: status,

      // Waktu server disimpan dalam WIB
      status_time: toWIBTimestamp()
    });

  if (error) {
    console.log("Status koneksi gagal disimpan");
  } else {
    console.log(`Status koneksi disimpan: ${status}`);
  }

  console.log();
}

// Menyimpan Data Peringatan
async function saveEventLog(data) {
  const { error } = await supabase
    .from("event_log")
    .insert({
      node_id: data.node_id,
      event_type: "PERINGATAN",

      // Disimpan langsung dalam WIB
      event_time: toWIBTimestamp(data.timestamp),

      description: `Kondisi ${data.condition} terkonfirmasi`,
      event_status: data.condition
    });

  if (error) {
    console.log("Peringatan gagal disimpan");
  } else {
    console.log("Peringatan berhasil disimpan");
  }

  console.log();
}


// Memproses Pesan MQTT
async function processMessage(topic, message) {

  // Menampilkan log Serial Monitor ESP32 pada terminal backend
  if (topic === TOPIC_SERIAL) {
    process.stdout.write(message);
    return;
  }

  // Memproses status ONLINE/OFFLINE
  if (topic === TOPIC_STATUS) {
    const connectionStatus = String(message || "")
      .trim()
      .toUpperCase();

    if (!["ONLINE", "OFFLINE"].includes(connectionStatus)) {
      console.log("Status koneksi tidak valid");
      return;
    }

    latestStatus = {
      node_id: NODE_ID,
      status: connectionStatus,
      received_at: toWIBTimestamp()
    };

    console.log(`STATUS: ${connectionStatus}`);

    if (connectionStatus !== lastConnectionStatus) {
      await saveConnectionStatus(connectionStatus);
      lastConnectionStatus = connectionStatus;
    }

    return;
  }

  try {
    const parsedData = JSON.parse(message);
    const data = normalizeTimestamp(parsedData);

    if (!validateSensorData(data)) {
      console.log("Data tidak valid");
      return;
    }

    // Memproses data berkala
    if (topic === TOPIC_BERKALA) {
      latestReading = data;

      console.log("Data BERKALA diterima");

      await saveSensorReading(data);
    }

    // Memproses data peringatan
    else if (topic === TOPIC_PERINGATAN) {
      warnings.push(data);

      // Membatasi data sementara
      if (warnings.length > 20) {
        warnings.shift();
      }

      console.log(
        `PERINGATAN diterima: ${data.condition}`
      );

      await saveEventLog(data);
    }

  } catch (error) {
    console.log(
      "Payload MQTT tidak dapat diproses"
    );
  }
}

// Ketika Terhubung ke EMQX Cloud
mqttClient.on("connect", () => {
  console.log("Terhubung ke EMQX Cloud");

  mqttClient.subscribe(
    TOPIC_ALL,
    { qos: 1 },
    (error) => {
      if (error) {
        console.log("Subscribe topic gagal");
      } else {
        console.log("Subscribe topic berhasil");
      }
    }
  );
});

// Ketika Menerima Pesan MQTT
mqttClient.on("message", (topic, message) => {
  processMessage(
    topic,
    message.toString()
  );
});

// Ketika MQTT Terputus
mqttClient.on("offline", () => {
  console.log("Koneksi EMQX terputus");
});

// Ketika Terjadi Error MQTT
mqttClient.on("error", (error) => {
  console.log(
    "MQTT Error:",
    error.message
  );
});

// Autentikasi Pengguna dan Hak Akses
function normalizeRole(role) {
  const value = String(role || "")
    .trim()
    .toLowerCase();

  if (
    value === "administrator" ||
    value === "admin"
  ) {
    return "administrator";
  }

  if (
    value === "laboran" ||
    value === "laboran/penanggung jawab"
  ) {
    return "laboran";
  }

  return null;
}

function isBanned(user) {
  if (!user?.banned_until) return false;

  return (
    new Date(user.banned_until).getTime() >
    Date.now()
  );
}

async function getAuthenticatedUser(req) {
  const header = String(
    req.headers.authorization || ""
  );

  const token = header.startsWith("Bearer ")
    ? header.slice(7).trim()
    : "";

  if (!token || token.length > 4096) {
    return null;
  }

  const { data, error } =
    await supabase.auth.getUser(token);

  if (
    error ||
    !data?.user ||
    isBanned(data.user)
  ) {
    return null;
  }

  return data.user;
}

async function getUserProfile(userId) {
  const { data, error } = await supabase
    .from("user_profile")
    .select("user_id, name, role")
    .eq("user_id", userId)
    .maybeSingle();

  if (error) throw error;

  return data;
}

async function requireAuthenticated(
  req,
  res,
  next
) {
  try {
    const user =
      await getAuthenticatedUser(req);

    if (!user) {
      return res.status(401).json({
        message: "Sesi login tidak valid"
      });
    }

    const profile =
      await getUserProfile(user.id);

    if (!profile) {
      return res.status(403).json({
        message:
          "Profil pengguna belum terdaftar"
      });
    }

    const role =
      normalizeRole(profile.role);

    if (!role) {
      return res.status(403).json({
        message:
          "Hak akses pengguna tidak valid"
      });
    }

    req.authUser = user;
    req.userProfile = {
      ...profile,
      role
    };

    next();

  } catch (error) {
    return res.status(500).json({
      message:
        "Autentikasi pengguna gagal diproses"
    });
  }
}

async function requireAdmin(
  req,
  res,
  next
) {
  return requireAuthenticated(
    req,
    res,
    () => {
      if (
        req.userProfile.role !==
        "administrator"
      ) {
        return res.status(403).json({
          message:
            "Akses hanya tersedia untuk Administrator"
        });
      }

      next();
    }
  );
}

async function buildManagedUser(
  authUser,
  profile
) {
  return {
    user_id: authUser.id,

    name:
      profile?.name ||
      authUser.user_metadata?.name ||
      "-",

    email:
      authUser.email || "-",

    role:
      normalizeRole(profile?.role) ||
      "laboran",

    active:
      !isBanned(authUser)
  };
}

// API Profil Pengguna yang Sedang Login
app.get(
  "/api/auth/profile",
  requireAuthenticated,
  async (req, res) => {
    res.json(
      await buildManagedUser(
        req.authUser,
        req.userProfile
      )
    );
  }
);

// API Daftar Pengguna - Administrator
app.get(
  "/api/admin/users",
  requireAdmin,
  async (req, res) => {

    const {
      data: authData,
      error: authError
    } =
      await supabase.auth.admin.listUsers({
        page: 1,
        perPage: 1000
      });

    if (authError) {
      return res.status(500).json({
        message:
          "Daftar akun Supabase Auth gagal dimuat"
      });
    }

    const {
      data: profiles,
      error: profileError
    } =
      await supabase
        .from("user_profile")
        .select(
          "user_id, name, role"
        );

    if (profileError) {
      return res.status(500).json({
        message:
          "Data User Profile gagal dimuat"
      });
    }

    const profileMap = new Map(
      (profiles || []).map(
        (profile) => [
          profile.user_id,
          profile
        ]
      )
    );

    const users = (
      authData.users || []
    )
      .filter(
        (user) =>
          profileMap.has(user.id)
      )
      .map((user) => {
        const profile =
          profileMap.get(user.id);

        return {
          user_id: user.id,
          name: profile.name,
          email: user.email || "-",

          role:
            normalizeRole(
              profile.role
            ) || "laboran",

          active:
            !isBanned(user)
        };
      });

    users.sort(
      (a, b) =>
        a.name.localeCompare(b.name)
    );

    res.json(users);
  }
);

// API Tambah Pengguna - Administrator
app.post(
  "/api/admin/users",
  requireAdmin,
  async (req, res) => {

    const name = String(
      req.body.name || ""
    ).trim();

    const email = String(
      req.body.email || ""
    )
      .trim()
      .toLowerCase();

    const password = String(
      req.body.password || ""
    );

    const role =
      normalizeRole(req.body.role);

    const active =
      req.body.active !== false;

    if (
      name.length < 3 ||
      !email ||
      password.length < 8 ||
      !role
    ) {
      return res.status(400).json({
        message:
          "Nama, email, kata sandi, atau hak akses tidak valid"
      });
    }

    const {
      data: created,
      error: createError
    } =
      await supabase
        .auth
        .admin
        .createUser({
          email,
          password,
          email_confirm: true,
          user_metadata: { name }
        });

    if (
      createError ||
      !created?.user
    ) {
      return res.status(400).json({
        message:
          createError?.message ||
          "Akun gagal dibuat"
      });
    }

    const userId =
      created.user.id;

    const { error: profileError } =
      await supabase
        .from("user_profile")
        .insert({
          user_id: userId,
          name,
          role
        });

    if (profileError) {
      await supabase
        .auth
        .admin
        .deleteUser(userId);

      return res.status(500).json({
        message:
          "User Profile gagal dibuat"
      });
    }

    if (!active) {
      await supabase
        .auth
        .admin
        .updateUserById(
          userId,
          {
            ban_duration: "876000h"
          }
        );
    }

    const { data: authUserData } =
      await supabase
        .auth
        .admin
        .getUserById(userId);

    res
      .status(201)
      .json(
        await buildManagedUser(
          authUserData.user ||
            created.user,
          { name, role }
        )
      );
  }
);

// API Edit Pengguna - Administrator
app.put(
  "/api/admin/users/:id",
  requireAdmin,
  async (req, res) => {

    const userId = req.params.id;

    const name = String(
      req.body.name || ""
    ).trim();

    const email = String(
      req.body.email || ""
    )
      .trim()
      .toLowerCase();

    const role =
      normalizeRole(req.body.role);

    const active =
      req.body.active !== false;

    if (
      name.length < 3 ||
      !email ||
      !role
    ) {
      return res.status(400).json({
        message:
          "Nama, email, atau hak akses tidak valid"
      });
    }

    if (
      userId === req.authUser.id &&
      (
        !active ||
        role !== "administrator"
      )
    ) {
      return res.status(400).json({
        message:
          "Administrator yang sedang login tidak dapat menonaktifkan atau menurunkan hak akses akunnya sendiri"
      });
    }

    const {
      data: updatedAuth,
      error: authError
    } =
      await supabase
        .auth
        .admin
        .updateUserById(
          userId,
          {
            email,
            user_metadata: { name },
            ban_duration:
              active
                ? "none"
                : "876000h"
          }
        );

    if (
      authError ||
      !updatedAuth?.user
    ) {
      return res.status(400).json({
        message:
          authError?.message ||
          "Akun gagal diperbarui"
      });
    }

    const {
      error: profileError
    } =
      await supabase
        .from("user_profile")
        .update({
          name,
          role
        })
        .eq(
          "user_id",
          userId
        );

    if (profileError) {
      return res.status(500).json({
        message:
          "User Profile gagal diperbarui"
      });
    }

    res.json(
      await buildManagedUser(
        updatedAuth.user,
        { name, role }
      )
    );
  }
);

// API Hapus Pengguna - Administrator
app.delete(
  "/api/admin/users/:id",
  requireAdmin,
  async (req, res) => {

    const userId =
      req.params.id;

    if (
      userId === req.authUser.id
    ) {
      return res.status(400).json({
        message:
          "Akun yang sedang digunakan tidak dapat dihapus"
      });
    }

    const { error } =
      await supabase
        .auth
        .admin
        .deleteUser(userId);

    if (error) {
      return res.status(400).json({
        message:
          error.message ||
          "Akun gagal dihapus"
      });
    }

    res.json({
      message:
        "Pengguna berhasil dihapus"
    });
  }
);

// API Status Ringkas - Pengguna Umum
app.get(
  "/api/public/status",
  async (req, res) => {

    const [
      readingResult,
      statusResult
    ] =
      await Promise.all([
        supabase
          .from("sensor_reading")
          .select(
            "node_id, timestamp, condition_status, smoke_value, temperature, flame_status"
          )
          .order(
            "timestamp",
            { ascending: false }
          )
          .limit(1)
          .maybeSingle(),

        supabase
          .from("node_status")
          .select(
            "node_id, location_name, connection_status, status_time"
          )
          .order(
            "status_time",
            { ascending: false }
          )
          .limit(1)
          .maybeSingle()
      ]);

    if (
      readingResult.error ||
      statusResult.error
    ) {
      return res.status(500).json({
        message:
          "Gagal mengambil status sistem"
      });
    }

    const reading =
      readingResult.data;

    const nodeStatus =
      statusResult.data;

    const isOnline =
      nodeStatus
        ? nodeStatus.connection_status ===
          "ONLINE"
        : Boolean(reading);

    if (
      !reading &&
      !nodeStatus
    ) {
      return res.status(404).json({
        message:
          "Status sistem belum tersedia"
      });
    }

    res.json({
      node_id:
        reading?.node_id ||
        nodeStatus?.node_id ||
        NODE_ID,

      location_name:
        nodeStatus?.location_name ||
        "Lab STI 801",

      condition_status:
        isOnline && reading
          ? reading.condition_status
          : "OFFLINE",

      // Nilai sensor yang dapat dilihat pengguna umum.
      smoke_value:
        isOnline && reading
          ? reading.smoke_value
          : null,

      temperature:
        isOnline && reading
          ? reading.temperature
          : null,

      flame_status:
        isOnline && reading
          ? reading.flame_status
          : null,

      timestamp:
        isOnline && reading
          ? reading.timestamp
          : nodeStatus?.status_time ||
            null
    });
  }
);

// API Data Sensor Terbaru
app.get(
  "/api/sensor/latest",
  requireAuthenticated,
  async (req, res) => {

    const { data, error } =
      await supabase
        .from("sensor_reading")
        .select(
          "reading_id, node_id, timestamp, smoke_value, temperature, flame_status, condition_status, alarm_status, relay_status, water_spray_status"
        )
        .order(
          "timestamp",
          { ascending: false }
        )
        .limit(1)
        .maybeSingle();

    if (error) {
      return res.status(500).json({
        message:
          "Gagal mengambil data sensor"
      });
    }

    if (!data) {
      return res.status(404).json({
        message:
          "Data sensor belum tersedia"
      });
    }

    res.json(data);
  }
);

// API Status Node
app.get(
  "/api/node/status",
  requireAuthenticated,
  async (req, res) => {

    const { data, error } =
      await supabase
        .from("node_status")
        .select(
          "status_id, node_id, location_name, connection_status, status_time"
        )
        .order(
          "status_time",
          { ascending: false }
        )
        .limit(1)
        .maybeSingle();

    if (error) {
      return res.status(500).json({
        message:
          "Gagal mengambil status node"
      });
    }

    if (!data) {
      return res.status(404).json({
        message:
          "Status node belum tersedia"
      });
    }

    res.json(data);
  }
);

// API Data Peringatan
app.get(
  "/api/warnings",
  async (req, res) => {

    const { data, error } =
      await supabase
        .from("event_log")
        .select(
          "event_id, node_id, event_type, event_time, description, event_status"
        )
        .order(
          "event_time",
          { ascending: false }
        );

    if (error) {
      return res.status(500).json({
        message:
          "Gagal mengambil data peringatan"
      });
    }

    res.json(data);
  }
);

// API Riwayat Data Sensor
app.get(
  "/api/sensor/history",
  requireAuthenticated,
  async (req, res) => {
    try {
      const period = String(req.query.period || "mingguan").toLowerCase();
      const offset = Number(req.query.offset || 0);
      if (!["harian", "mingguan", "bulanan"].includes(period) ||
          !Number.isSafeInteger(offset) || offset > 0 || offset < -36500) {
        return res.status(400).json({ message: "Periode atau offset tidak valid" });
      }
      const now = getWIBNow();
      const y = now.getUTCFullYear(), m = now.getUTCMonth(), d = now.getUTCDate();
      const dayMs = 86400000;
      const pad = n => String(n).padStart(2, "0");
      const months = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"];
      const fullMonths = ["Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli", "Agustus", "September", "Oktober", "November", "Desember"];
      const date = t => `${pad(t.getUTCDate())} ${months[t.getUTCMonth()]} ${t.getUTCFullYear()}`;
      let start, end, dateLabel, seconds;
      if (period === "harian") {
        start = createWIBDate(y, m, d + offset);
        end = new Date(start.getTime() + dayMs);
        dateLabel = date(start);
        seconds = 3600;
      } else if (period === "bulanan") {
        start = createWIBDate(y, m + offset, 1);
        end = createWIBDate(y, m + offset + 1, 1);
        dateLabel = `${fullMonths[start.getUTCMonth()]} ${start.getUTCFullYear()}`;
        seconds = 86400;
      } else {
        start = createWIBDate(y, m, d + offset * 7 - 6);
        end = createWIBDate(y, m, d + offset * 7 + 1);
        dateLabel = `${date(start)} - ${date(new Date(end.getTime() - dayMs))}`;
        seconds = 86400;
      }
      // Agregasi dilakukan di PostgreSQL agar tidak terpotong batas baris API.
      const { data, error } = await supabase.rpc("history_summary_v2", {
        p_node: NODE_ID,
        p_start: formatTimestamp(start),
        p_end: formatTimestamp(end),
        p_bucket_seconds: seconds,
      });
      if (error) throw error;
      const rows = data || [];
      const total = rows.find(r => r.bucket_index === null);
      if (!total) throw new Error("Ringkasan periode tidak tersedia");
      const byIndex = new Map(rows.filter(r => r.bucket_index !== null).map(r => [Number(r.bucket_index), r]));
      const stats = (r, prefix) => ({
        count: Number(r[`${prefix}_count`] ?? 0),
        min: r[`${prefix}_min`] == null ? null : Number(r[`${prefix}_min`]),
        max: r[`${prefix}_max`] == null ? null : Number(r[`${prefix}_max`]),
        avg: r[`${prefix}_avg`] == null ? null : Number(r[`${prefix}_avg`]),
      });
      const summarize = r => ({
        records: Number(r.records ?? 0),
        smoke: stats(r, "smoke"),
        temperature: stats(r, "temp"),
        flameCount: Number(r.flame_count ?? 0),
        flameDetected: Number(r.flame_detected ?? 0),
      });
      const n = Math.round((end - start) / (seconds * 1000));
      const buckets = Array.from({ length: n }, (_, i) => {
        const t = new Date(start.getTime() + i * seconds * 1000);
        const hour = pad(t.getUTCHours());
        return {
          label: period === "harian" ? hour : pad(t.getUTCDate()),
          interval: period === "harian" ? `${hour}:00-${pad(t.getUTCHours() + 1)}:00` : date(t),
          ...summarize(byIndex.get(i) || {}),
        };
      });
      res.json({ dateLabel, totalRecords: Number(total.records ?? 0),
        summary: summarize(total), buckets,
        labels: buckets.map(b => b.label),
        temperature: buckets.map(b => b.temperature.avg),
        smoke: buckets.map(b => b.smoke.avg),
        flame: buckets.map(b => b.flameCount === 0 ? null : b.flameDetected > 0 ? 1 : 0),
      });
    } catch (err) {
      console.error("Gagal memproses histori:", err.message);
      res.status(500).json({ message: "Terjadi kesalahan saat memproses riwayat" });
    }
  }
);

// API Status Backend
app.get("/", (req, res) => {
  res.json({
    message:
      "Node.js Proteksi Dini Kebakaran Aktif"
  });
});

// Menjalankan Server
const PORT =
  Number(
    process.env.PORT || 3000
  );

const DISCOVERY_PORT =
  Number(
    process.env.DISCOVERY_PORT ||
    4210
  );

const HTTPS_KEY_PATH =
  String(
    process.env.HTTPS_KEY_PATH ||
    ""
  ).trim();

const HTTPS_CERT_PATH =
  String(
    process.env.HTTPS_CERT_PATH ||
    ""
  ).trim();

// Discovery backend untuk aplikasi di jaringan lokal
function startDiscoveryServer(protocol) {
  const discoveryServer =
    dgram.createSocket("udp4");

  discoveryServer.on(
    "message",
    (message, remote) => {

      if (
        message.toString().trim() !==
        "DISCOVER_PROTEKSI_BACKEND"
      ) {
        return;
      }

      const response =
        Buffer.from(
          `PROTEKSI_BACKEND|${protocol}|${PORT}`
        );

      discoveryServer.send(
        response,
        remote.port,
        remote.address
      );
    }
  );

  discoveryServer.on(
    "error",
    (error) => {
      console.log(
        "Discovery backend error:",
        error.message
      );
    }
  );

  discoveryServer.bind(
    DISCOVERY_PORT,
    "0.0.0.0",
    () => {

      discoveryServer.setBroadcast(true);

      console.log(
        `Discovery backend aktif pada UDP ${DISCOVERY_PORT}`
      );
    }
  );
}

if (
  HTTPS_KEY_PATH &&
  HTTPS_CERT_PATH
) {

  try {
    const server =
      https.createServer(
        {
          key:
            fs.readFileSync(
              HTTPS_KEY_PATH
            ),

          cert:
            fs.readFileSync(
              HTTPS_CERT_PATH
            )
        },
        app
      );

    server.listen(
      PORT,
      "0.0.0.0",
      () => {
        console.log(
          `Node.js HTTPS berjalan pada port ${PORT}`
        );

        startDiscoveryServer(
          "https"
        );
      }
    );

  } catch (error) {
    console.error(
      "Konfigurasi HTTPS gagal:",
      error.message
    );

    process.exit(1);
  }

} else {

  app.listen(
    PORT,
    "0.0.0.0",
    () => {

      console.log(
        `Node.js HTTP berjalan pada port ${PORT}`
      );

      startDiscoveryServer(
        "http"
      );
    }
  );
}