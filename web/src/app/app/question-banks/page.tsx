"use client";

import React, { useEffect, useMemo, useState } from "react";
import {
  BookOpen,
  Search,
  FileText,
  ExternalLink,
  Loader2,
  ShieldCheck,
  Sparkles,
  Filter,
} from "lucide-react";
import { supabase } from "@/lib/supabaseClient";
import { useCurrentUser } from "@/lib/useUser";

interface QuestionBankItem {
  id: string;
  department: string;
  scheme: string;
  semester: string;
  course_code: string;
  course_name: string;
  file_name: string;
  storage_path: string;
  size_bytes: number;
}

const DEPARTMENTS = [
  "All",
  "Computer Science & Engineering",
  "Artificial Intelligence (CSE AI)",
  "Chemical Engineering",
  "Civil Engineering",
];

const SCHEMES = ["All", "2024 Scheme", "2023 Scheme"];

const SEMESTERS = [
  "All",
  "Semester 1",
  "Semester 2",
  "Semester 3",
  "Semester 4",
  "Semester 5",
  "Semester 6",
  "Semester 7",
  "Semester 8",
];

function formatBytes(bytes: number): string {
  if (!bytes || bytes <= 0) return "PDF";
  if (bytes < 1024 * 1024) return `${Math.round(bytes / 1024)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

export default function QuestionBanksPage() {
  const { user } = useCurrentUser();
  const [items, setItems] = useState<QuestionBankItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  const [search, setSearch] = useState("");
  const [department, setDepartment] = useState("All");
  const [scheme, setScheme] = useState("All");
  const [semester, setSemester] = useState("All");
  const [openingId, setOpeningId] = useState<string | null>(null);

  useEffect(() => {
    if (!user) return;
    let active = true;

    async function loadCatalog() {
      setLoading(true);
      setErrorMsg(null);
      try {
        const { data, error } = await supabase
          .from("question_banks")
          .select("*")
          .order("semester", { ascending: true })
          .order("course_code", { ascending: true })
          .limit(1000);

        if (error) throw error;
        if (active) {
          setItems((data as QuestionBankItem[]) || []);
        }
      } catch (err: any) {
        if (active) {
          setErrorMsg(err?.message || "Failed to load TKMCE Question Banks.");
        }
      } finally {
        if (active) setLoading(false);
      }
    }

    loadCatalog();
    return () => {
      active = false;
    };
  }, [user]);

  const filteredItems = useMemo(() => {
    const q = search.trim().toLowerCase();
    return items.filter((item) => {
      if (department !== "All" && item.department !== department) return false;
      if (scheme !== "All" && item.scheme !== scheme) return false;
      if (semester !== "All" && item.semester !== semester) return false;
      if (
        q &&
        !item.course_code.toLowerCase().includes(q) &&
        !item.course_name.toLowerCase().includes(q)
      ) {
        return false;
      }
      return true;
    });
  }, [items, department, scheme, semester, search]);

  const handleOpenPdf = async (item: QuestionBankItem) => {
    if (openingId) return;
    setOpeningId(item.id);
    setErrorMsg(null);
    try {
      const { data, error } = await supabase.storage
        .from("question-banks")
        .createSignedUrl(item.storage_path, 300);

      if (error || !data?.signedUrl) {
        throw error || new Error("Could not generate secure download link.");
      }

      window.open(data.signedUrl, "_blank", "noopener,noreferrer");
    } catch (err: any) {
      setErrorMsg(err?.message || `Failed to open ${item.course_code}`);
    } finally {
      setOpeningId(null);
    }
  };

  return (
    <div className="p-4 sm:p-6 lg:p-8 max-w-7xl mx-auto space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div className="space-y-1">
          <div className="inline-flex items-center gap-2 px-2.5 py-1 rounded-full bg-brand-teal/10 border border-brand-teal/30 text-[11px] font-semibold text-brand-teal">
            <ShieldCheck className="w-3.5 h-3.5" />
            <span>Authenticated TKMCE Academic Vault • 2023 &amp; 2024 Schemes</span>
          </div>
          <h1 className="text-2xl font-extrabold text-white flex items-center gap-2.5">
            <BookOpen className="w-6 h-6 text-brand-purple" />
            <span>TKMCE Question Banks</span>
          </h1>
          <p className="text-xs text-brand-muted">
            Module I–V Part A &amp; Part B banks, official CO sample questions, and model papers across{" "}
            <span className="text-white font-semibold">{items.length}</span> subjects
          </p>
        </div>
      </div>

      {/* Search & Filters */}
      <div className="glass-panel rounded-tk-card p-4 space-y-4">
        <div className="flex flex-col md:flex-row gap-3">
          <div className="relative flex-1">
            <Search className="w-4 h-4 text-brand-muted absolute left-3.5 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search by course code or subject (e.g. 24CST, Calculus, Machine Learning)..."
              className="w-full pl-10 pr-4 py-2.5 rounded-xl bg-brand-navy border border-brand-border/80 text-xs text-white placeholder:text-brand-muted focus:outline-none focus:border-brand-purple"
            />
          </div>

          <div className="flex gap-2.5">
            <select
              value={scheme}
              onChange={(e) => setScheme(e.target.value)}
              className="px-3 py-2.5 rounded-xl bg-brand-navy border border-brand-border/80 text-xs font-semibold text-white focus:outline-none focus:border-brand-purple"
            >
              {SCHEMES.map((s) => (
                <option key={s} value={s}>
                  {s === "All" ? "All Schemes" : s}
                </option>
              ))}
            </select>

            <select
              value={semester}
              onChange={(e) => setSemester(e.target.value)}
              className="px-3 py-2.5 rounded-xl bg-brand-navy border border-brand-border/80 text-xs font-semibold text-white focus:outline-none focus:border-brand-purple"
            >
              {SEMESTERS.map((sem) => (
                <option key={sem} value={sem}>
                  {sem === "All" ? "All Semesters" : sem}
                </option>
              ))}
            </select>
          </div>
        </div>

        {/* Department Pills */}
        <div className="flex items-center gap-2 overflow-x-auto pb-1 scrollbar-none">
          <Filter className="w-3.5 h-3.5 text-brand-muted flex-shrink-0" />
          {DEPARTMENTS.map((dept) => (
            <button
              key={dept}
              onClick={() => setDepartment(dept)}
              className={`px-3 py-1.5 rounded-full text-xs font-semibold whitespace-nowrap transition-all ${
                department === dept
                  ? "bg-brand-purple text-white shadow-purple-glow"
                  : "bg-brand-navy text-brand-muted hover:text-white border border-brand-border/70"
              }`}
            >
              {dept}
            </button>
          ))}
        </div>
      </div>

      {errorMsg && (
        <div className="p-3.5 rounded-xl bg-red-500/10 border border-red-500/30 text-xs text-red-300">
          {errorMsg}
        </div>
      )}

      {/* Content */}
      {loading ? (
        <div className="py-20 flex flex-col items-center justify-center text-brand-muted">
          <Loader2 className="w-8 h-8 animate-spin text-brand-purple mb-3" />
          <p className="text-xs">Loading TKMCE Question Bank catalog...</p>
        </div>
      ) : filteredItems.length === 0 ? (
        <div className="glass-panel rounded-tk-card p-12 text-center space-y-2">
          <Sparkles className="w-8 h-8 text-brand-purple mx-auto opacity-70" />
          <h3 className="text-sm font-bold text-white">No Matching Question Banks</h3>
          <p className="text-xs text-brand-muted">
            Try clearing a filter or searching with a different course code.
          </p>
        </div>
      ) : (
        <>
          <div className="flex items-center justify-between text-xs text-brand-muted">
            <span>
              Showing <span className="text-white font-semibold">{filteredItems.length}</span>{" "}
              question bank{filteredItems.length === 1 ? "" : "s"}
            </span>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            {filteredItems.map((item) => {
              const isBusy = openingId === item.id;
              return (
                <div
                  key={item.id}
                  className="glass-panel glass-panel-hover rounded-tk-card p-4 flex flex-col justify-between gap-4"
                >
                  <div className="space-y-2.5">
                    <div className="flex items-center justify-between gap-2">
                      <span className="px-2 py-0.5 rounded-md bg-brand-teal/15 border border-brand-teal/30 text-[11px] font-bold text-brand-teal">
                        {item.course_code}
                      </span>
                      <span className="text-[11px] text-brand-muted font-medium">
                        {item.semester} • {item.scheme}
                      </span>
                    </div>

                    <h3 className="text-sm font-bold text-white leading-snug line-clamp-2">
                      {item.course_name}
                    </h3>

                    <p className="text-[11px] text-brand-muted">
                      {item.department} • {formatBytes(item.size_bytes)}
                    </p>
                  </div>

                  <button
                    onClick={() => handleOpenPdf(item)}
                    disabled={isBusy}
                    className="w-full inline-flex items-center justify-center gap-2 py-2 px-3 rounded-tk-btn bg-brand-purple/20 hover:bg-brand-purple text-brand-lavender hover:text-white border border-brand-purple/40 text-xs font-semibold transition-all disabled:opacity-60"
                  >
                    {isBusy ? (
                      <>
                        <Loader2 className="w-3.5 h-3.5 animate-spin" />
                        <span>Preparing PDF...</span>
                      </>
                    ) : (
                      <>
                        <FileText className="w-3.5 h-3.5" />
                        <span>Open Question Bank PDF</span>
                        <ExternalLink className="w-3 h-3 ml-auto opacity-80" />
                      </>
                    )}
                  </button>
                </div>
              );
            })}
          </div>
        </>
      )}
    </div>
  );
}
