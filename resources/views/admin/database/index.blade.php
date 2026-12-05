@extends('layouts.app')
@section('title', 'Kelola Database')

@section('content')
<div class="row g-4">

    {{-- Panel Ekspor Database --}}
    <div class="col-12 col-lg-6">
        <div class="card border-0 shadow-sm h-100">
            <div class="card-header bg-white fw-semibold">
                <i class="bi bi-cloud-arrow-down me-1"></i> Ekspor Database (Backup)
            </div>
            <div class="card-body">
                <p class="small text-muted mb-3">
                    Unduh seluruh data aplikasi (tahun ajaran, kelas, guru, siswa, nilai, absensi, dll.)
                    ke dalam satu file <strong>.json</strong>. Gunakan file ini untuk memindahkan data ke
                    komputer lain atau sebagai cadangan.
                </p>

                {{-- Statistik Tabel --}}
                <div class="mb-3">
                    <div class="small fw-semibold text-muted mb-2">Statistik Data Saat Ini:</div>
                    <div class="row g-2">
                        @php
                            $icons = [
                                'pengaturan' => 'gear',
                                'tahun_ajaran' => 'calendar-range',
                                'users' => 'person-badge',
                                'kelas' => 'door-open',
                                'mata_pelajaran' => 'journal-bookmark',
                                'mapel_jenjang' => 'diagram-2',
                                'kelas_mapel' => 'diagram-3',
                                'guru_mapel_kelas' => 'person-check',
                                'wali_kelas' => 'person-hearts',
                                'siswa' => 'people',
                                'nilai' => 'pencil-square',
                                'absensi' => 'calendar-check',
                            ];
                            $labels = [
                                'pengaturan' => 'Pengaturan',
                                'tahun_ajaran' => 'Tahun Ajaran',
                                'users' => 'Pengguna',
                                'kelas' => 'Kelas',
                                'mata_pelajaran' => 'Mata Pelajaran',
                                'mapel_jenjang' => 'Mapel Jenjang',
                                'kelas_mapel' => 'Kelas-Mapel',
                                'guru_mapel_kelas' => 'Pengampu',
                                'wali_kelas' => 'Wali Kelas',
                                'siswa' => 'Siswa',
                                'nilai' => 'Nilai',
                                'absensi' => 'Absensi',
                            ];
                        @endphp
                        @foreach($stats as $table => $count)
                            <div class="col-6 col-md-4">
                                <div class="border rounded p-2 text-center bg-light">
                                    <i class="bi bi-{{ $icons[$table] ?? 'table' }} text-success"></i>
                                    <div class="fw-bold">{{ number_format($count) }}</div>
                                    <div class="small text-muted">{{ $labels[$table] ?? $table }}</div>
                                </div>
                            </div>
                        @endforeach
                    </div>
                </div>

                <a href="{{ route('admin.database.export') }}" class="btn btn-primary w-100">
                    <i class="bi bi-download me-1"></i> Ekspor & Unduh Backup Sekarang
                </a>
            </div>
        </div>
    </div>

    {{-- Panel Impor Database --}}
    <div class="col-12 col-lg-6">
        <div class="card border-0 shadow-sm h-100">
            <div class="card-header bg-white fw-semibold">
                <i class="bi bi-cloud-arrow-up me-1"></i> Impor Database (Restore)
            </div>
            <div class="card-body">
                <div class="alert alert-warning small py-2 mb-3">
                    <i class="bi bi-exclamation-triangle me-1"></i>
                    <strong>Peringatan:</strong> Impor akan <strong>mengganti seluruh data</strong> yang ada
                    saat ini. Pastikan Anda sudah mengekspor data lama sebagai cadangan sebelum mengimpor.
                    Setelah impor berhasil, Anda akan diminta login ulang.
                </div>

                <form action="{{ route('admin.database.import') }}" method="POST"
                      enctype="multipart/form-data"
                      onsubmit="return confirm('PERINGATAN!\n\nSeluruh data yang ada akan DIGANTI dengan data dari file backup.\n\nSudah yakin ingin melanjutkan?')">
                    @csrf
                    <div class="mb-3">
                        <label class="form-label small fw-semibold">Pilih File Backup (.json)</label>
                        <input type="file" name="backup_file" class="form-control" accept=".json" required>
                        <div class="form-text small">
                            File ini dihasilkan dari fitur <strong>Ekspor Database</strong>. Format: <code>erapor_backup_YYYY-MM-DD_HHmmss.json</code>
                        </div>
                    </div>
                    <button type="submit" class="btn btn-danger w-100">
                        <i class="bi bi-upload me-1"></i> Impor & Ganti Seluruh Data
                    </button>
                </form>
            </div>
        </div>
    </div>

    {{-- Daftar Backup Tersimpan di Server --}}
    <div class="col-12">
        <div class="card border-0 shadow-sm">
            <div class="card-header bg-white fw-semibold">
                <i class="bi bi-archive me-1"></i> Riwayat Backup Tersimpan di Server
            </div>
            <div class="card-body p-0">
                @if(count($backups) > 0)
                    <div class="table-responsive">
                        <table class="table table-hover table-sm mb-0 align-middle">
                            <thead class="table-light">
                                <tr>
                                    <th class="ps-3">Nama File</th>
                                    <th>Ukuran</th>
                                    <th>Tanggal</th>
                                    <th class="text-end pe-3">Aksi</th>
                                </tr>
                            </thead>
                            <tbody>
                                @foreach($backups as $bk)
                                    <tr>
                                        <td class="ps-3">
                                            <code class="small">{{ $bk['name'] }}</code>
                                        </td>
                                        <td>
                                            @if($bk['size'] >= 1048576)
                                                {{ number_format($bk['size'] / 1048576, 1) }} MB
                                            @else
                                                {{ number_format($bk['size'] / 1024, 0) }} KB
                                            @endif
                                        </td>
                                        <td class="small text-muted">{{ $bk['date'] }}</td>
                                        <td class="text-end pe-3">
                                            <a href="{{ route('admin.database.download', $bk['name']) }}"
                                               class="btn btn-sm btn-outline-primary py-0">
                                                <i class="bi bi-download"></i> Unduh
                                            </a>
                                            <form action="{{ route('admin.database.destroy', $bk['name']) }}"
                                                  method="POST" class="d-inline"
                                                  onsubmit="return confirm('Hapus file backup ini?')">
                                                @csrf @method('DELETE')
                                                <button type="submit" class="btn btn-sm btn-outline-danger py-0">
                                                    <i class="bi bi-trash"></i>
                                                </button>
                                            </form>
                                        </td>
                                    </tr>
                                @endforeach
                            </tbody>
                        </table>
                    </div>
                @else
                    <div class="text-center text-muted py-4">
                        <i class="bi bi-archive fs-3 d-block mb-2"></i>
                        Belum ada file backup tersimpan.
                    </div>
                @endif
            </div>
        </div>
    </div>
</div>
@endsection
