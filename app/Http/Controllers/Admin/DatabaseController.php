<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class DatabaseController extends Controller
{
    /**
     * Urutan tabel sesuai dependency (FK).
     * Import harus INSERT dalam urutan ini, TRUNCATE dalam urutan terbalik.
     */
    private array $tableOrder = [
        'pengaturan',
        'tahun_ajaran',
        'users',
        'kelas',
        'mata_pelajaran',
        'mapel_jenjang',
        'kelas_mapel',
        'guru_mapel_kelas',
        'wali_kelas',
        'siswa',
        'nilai',
        'absensi',
    ];

    /**
     * Halaman utama Kelola Database.
     */
    public function index()
    {
        $stats = [];
        foreach ($this->tableOrder as $table) {
            $stats[$table] = DB::table($table)->count();
        }

        // Daftar file backup yang tersimpan di server
        $backupDir = storage_path('app/backups');
        $backups = [];
        if (is_dir($backupDir)) {
            $files = glob($backupDir . '/*.json');
            usort($files, fn($a, $b) => filemtime($b) - filemtime($a));
            foreach ($files as $file) {
                $backups[] = [
                    'name' => basename($file),
                    'size' => filesize($file),
                    'date' => date('d M Y, H:i', filemtime($file)),
                ];
            }
        }

        return view('admin.database.index', compact('stats', 'backups'));
    }

    /**
     * Ekspor seluruh data aplikasi ke file JSON lalu unduh.
     */
    public function export()
    {
        $data = [
            'meta' => [
                'app'         => 'E-Rapor Darul Kholidin',
                'version'     => '1.0',
                'exported_at' => now()->toIso8601String(),
                'db_driver'   => config('database.default'),
                'tables'      => [],
            ],
            'tables' => [],
        ];

        foreach ($this->tableOrder as $table) {
            $rows = DB::table($table)->get()->map(fn($row) => (array) $row)->toArray();
            $data['tables'][$table] = $rows;
            $data['meta']['tables'][$table] = count($rows);
        }

        $filename = 'erapor_backup_' . now()->format('Y-m-d_His') . '.json';

        // Simpan salinan di server
        $backupDir = storage_path('app/backups');
        if (!is_dir($backupDir)) {
            mkdir($backupDir, 0755, true);
        }
        file_put_contents(
            $backupDir . '/' . $filename,
            json_encode($data, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE)
        );

        return response()->download($backupDir . '/' . $filename);
    }

    /**
     * Impor database dari file backup JSON.
     */
    public function import(Request $request)
    {
        $request->validate([
            'backup_file' => ['required', 'file', 'max:102400'], // maks 100 MB
        ], [
            'backup_file.required' => 'Pilih file backup terlebih dahulu.',
            'backup_file.max'      => 'Ukuran file backup maksimal 100 MB.',
        ]);

        $file = $request->file('backup_file');

        if (strtolower($file->getClientOriginalExtension()) !== 'json') {
            return back()->with('error', 'File harus berformat .json (hasil ekspor dari E-Rapor).');
        }

        $json = file_get_contents($file->getRealPath());
        $data = json_decode($json, true);

        if (!$data || !isset($data['tables']) || !isset($data['meta'])) {
            return back()->with('error', 'Format file backup tidak valid. Pastikan file ini berasal dari fitur Ekspor Database E-Rapor.');
        }

        DB::beginTransaction();
        try {
            // Nonaktifkan pengecekan Foreign Key sementara
            $driver = config('database.default');
            if ($driver === 'pgsql') {
                DB::statement('SET session_replication_role = replica;');
            } elseif ($driver === 'sqlite') {
                DB::statement('PRAGMA foreign_keys = OFF;');
            }

            // Kosongkan tabel dalam urutan terbalik (child → parent)
            foreach (array_reverse($this->tableOrder) as $table) {
                if (isset($data['tables'][$table])) {
                    DB::table($table)->delete();
                }
            }

            // Insert data dalam urutan benar (parent → child)
            foreach ($this->tableOrder as $table) {
                if (!empty($data['tables'][$table])) {
                    foreach (array_chunk($data['tables'][$table], 100) as $chunk) {
                        DB::table($table)->insert($chunk);
                    }

                    // Reset sequence PostgreSQL agar ID berikutnya benar
                    if ($driver === 'pgsql') {
                        $maxId = DB::table($table)->max('id');
                        if ($maxId) {
                            $seq = DB::selectOne(
                                "SELECT pg_get_serial_sequence(?, 'id') as seq",
                                [$table]
                            );
                            if ($seq && $seq->seq) {
                                DB::statement("SELECT setval('{$seq->seq}', {$maxId})");
                            }
                        }
                    }
                }
            }

            // Aktifkan kembali FK
            if ($driver === 'pgsql') {
                DB::statement('SET session_replication_role = DEFAULT;');
            } elseif ($driver === 'sqlite') {
                DB::statement('PRAGMA foreign_keys = ON;');
            }

            // Bersihkan tabel sesi & cache agar user login ulang
            if (\Schema::hasTable('sessions')) {
                DB::table('sessions')->delete();
            }
            if (\Schema::hasTable('cache')) {
                DB::table('cache')->delete();
            }

            DB::commit();

            // Simpan juga salinan file yang diimpor di server
            $backupDir = storage_path('app/backups');
            if (!is_dir($backupDir)) {
                mkdir($backupDir, 0755, true);
            }
            $file->move($backupDir, 'imported_' . now()->format('Y-m-d_His') . '.json');

            // Logout user setelah impor (sesi direset)
            auth()->logout();
            $request->session()->invalidate();
            $request->session()->regenerateToken();

            return redirect()->route('login')->with('success', 'Database berhasil diimpor! Silakan login kembali dengan akun yang ada di data backup.');
        } catch (\Exception $e) {
            DB::rollBack();

            // Pastikan FK constraint diaktifkan kembali
            try {
                if ($driver === 'pgsql') {
                    DB::statement('SET session_replication_role = DEFAULT;');
                } elseif ($driver === 'sqlite') {
                    DB::statement('PRAGMA foreign_keys = ON;');
                }
            } catch (\Exception $ignored) {
            }

            return back()->with('error', 'Gagal mengimpor database: ' . $e->getMessage());
        }
    }

    /**
     * Unduh file backup tertentu yang tersimpan di server.
     */
    public function download(string $filename)
    {
        // Sanitasi nama file — cegah directory traversal
        $filename = basename($filename);
        $path = storage_path('app/backups/' . $filename);

        if (!file_exists($path)) {
            return back()->with('error', 'File backup tidak ditemukan.');
        }

        return response()->download($path);
    }

    /**
     * Hapus file backup dari server.
     */
    public function destroy(string $filename)
    {
        $filename = basename($filename);
        $path = storage_path('app/backups/' . $filename);

        if (file_exists($path)) {
            unlink($path);
            return back()->with('success', "File backup \"{$filename}\" berhasil dihapus.");
        }

        return back()->with('error', 'File backup tidak ditemukan.');
    }
}
