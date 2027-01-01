// edge function push onesignal
import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const ONESIGNAL_APP_ID = Deno.env.get("ONESIGNAL_APP_ID") ?? "";
const ONESIGNAL_REST_API_KEY = Deno.env.get("ONESIGNAL_REST_API_KEY") ?? "";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

async function sendOneSignal(payload: Record<string, unknown>) {
  const res = await fetch("https://api.onesignal.com/notifications", {
    method: "POST",
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      Authorization: `Key ${ONESIGNAL_REST_API_KEY}`,
    },
    body: JSON.stringify({
      app_id: ONESIGNAL_APP_ID,
      target_channel: "push",
      priority: 10,
      ...payload,
    }),
  });
  const text = await res.text();
  return { ok: res.ok, status: res.status, body: text };
}

serve(async (req) => {
  try {
    if (!ONESIGNAL_APP_ID || !ONESIGNAL_REST_API_KEY) {
      return new Response(
        JSON.stringify({ error: "ONESIGNAL secrets belum diisi" }),
        { status: 500, headers: { "Content-Type": "application/json" } },
      );
    }

    const body = await req.json();
    const { table, type, record, old_record } = body;

    const isDistribusiDibuka =
      table === "distribusi_gas" &&
      record?.status === "dibuka" &&
      (type === "INSERT" || old_record?.status !== "dibuka");

    if (isDistribusiDibuka) {
      const agenId = record.agen_id;
      let namaPangkalan = "pangkalan yang Anda ikuti";
      let followerIds: string[] = [];

      let daftarTerbaca = false;

      if (SUPABASE_URL && SUPABASE_SERVICE_ROLE_KEY && agenId) {
        const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
        const [pangkalanRes, followRes] = await Promise.all([
          supabase
            .from("agen_pangkalan")
            .select("nama_pangkalan")
            .eq("id", agenId)
            .maybeSingle(),
          supabase
            .from("follow_agen")
            .select("pelanggan_id")
            .eq("agen_id", agenId)
            .eq("notif_aktif", true),
        ]);

        if (pangkalanRes.data?.nama_pangkalan) {
          namaPangkalan = pangkalanRes.data.nama_pangkalan;
        }
        if (followRes.error) {
          console.error("Gagal membaca follow_agen:", followRes.error.message);
        } else if (Array.isArray(followRes.data)) {
          daftarTerbaca = true;
          followerIds = followRes.data
            .map((r: { pelanggan_id?: string }) => r.pelanggan_id)
            .filter((id): id is string => Boolean(id));
        }
      }

      const judul = `Gas dibagikan di ${namaPangkalan}`;
      const isi = `Pembagian gas telah dimulai! Stok online ${record.stok_sisa ?? 0} tabung. Segera pesan (batas ambil 30 menit).`;

      if (followerIds.length > 0) {
        const result = await sendOneSignal({
          include_aliases: { external_id: followerIds },
          headings: { en: judul, id: judul },
          contents: { en: isi, id: isi },
          data: { distribusi_id: record.id, agen_id: agenId },
        });
        return new Response(
          JSON.stringify({ mode: "external_id", count: followerIds.length, result }),
          { status: 200, headers: { "Content-Type": "application/json" } },
        );
      }

      if (daftarTerbaca) {
        return new Response(
          JSON.stringify({ mode: "tanpa_penerima" }),
          { status: 200, headers: { "Content-Type": "application/json" } },
        );
      }

      const result = await sendOneSignal({
        filters: [
          {
            field: "tag",
            key: `follow_${agenId}`,
            relation: "=",
            value: "1",
          },
        ],
        headings: { en: judul, id: judul },
        contents: { en: isi, id: isi },
        data: { distribusi_id: record.id, agen_id: agenId },
      });
      return new Response(
        JSON.stringify({ mode: "tag_fallback", result }),
        { status: 200, headers: { "Content-Type": "application/json" } },
      );
    }

    if (
      table === "pesanan_otw" &&
      type === "UPDATE" &&
      old_record?.status === "sedang_otw" &&
      record?.pelanggan_id
    ) {
      let judul = "";
      let isi = "";
      if (record.status === "sudah_diambil") {
        judul = "Gas Sudah Diambil";
        isi = `Tiket ${record.kode_booking} selesai. Terima kasih!`;
      } else if (record.status === "kedaluwarsa") {
        judul = "Tiket Kedaluwarsa (30 Menit)";
        isi = `Tiket ${record.kode_booking} lewat batas 30 menit dan stok dikembalikan.`;
      } else if (record.status === "dibatalkan") {
        judul = "Pesanan Dibatalkan";
        isi = `Tiket ${record.kode_booking} dibatalkan.`;
      }

      if (judul) {
        const result = await sendOneSignal({
          include_aliases: { external_id: [record.pelanggan_id] },
          headings: { en: judul, id: judul },
          contents: { en: isi, id: isi },
          data: { pesanan_id: record.id },
        });
        return new Response(JSON.stringify(result), {
          status: 200,
          headers: { "Content-Type": "application/json" },
        });
      }
    }

    return new Response(JSON.stringify({ skipped: true }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
  } catch (e) {
    return new Response(JSON.stringify({ error: String(e) }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
