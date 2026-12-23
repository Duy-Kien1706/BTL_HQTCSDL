<?php

namespace App\Http\Controllers;

use App\Models\Category;
use App\Models\Employee;
use App\Models\Medicine;
use App\Models\Supplier;
use Illuminate\Support\Facades\DB;

class DashboardController extends Controller
{
    /**
     * Tổng hợp số liệu trực tiếp từ các View & bảng của PharmacyManagementDB (SQL Server)
     */
    public function index()
    {
        $stockSummary = DB::table('vw_AvailableStockByDrug')->get();
        $expiringSoon = DB::table('vw_ExpiringBatches30Days')->count();

        $totalRevenue = (float) DB::table('SalesInvoices')
            ->where('Status', 'COMPLETED')
            ->sum('FinalAmount');

        $todayRevenue = (float) DB::table('SalesInvoices')
            ->where('Status', 'COMPLETED')
            ->whereRaw('CAST(InvoiceDate AS DATE) = CAST(SYSDATETIME() AS DATE)')
            ->sum('FinalAmount');

        $totalInvoices = (int) DB::table('SalesInvoices')
            ->where('Status', 'COMPLETED')
            ->count();

        $stats = [
            'total_medicines' => Medicine::where('IsActive', 1)->count(),
            'total_categories' => Category::count(),
            'total_staff' => Employee::where('IsActive', 1)->count(),
            'total_stock' => (int) $stockSummary->sum('AvailableStock'),
            'low_stock' => (int) $stockSummary->where('StockStatus', 'Cần nhập thêm')->count(),
            'expiring_soon' => $expiringSoon,
            'total_revenue' => $totalRevenue,
            'today_revenue' => $todayRevenue,
            'total_invoices' => $totalInvoices,
            'total_suppliers' => Supplier::where('IsActive', 1)->count(),
        ];

        return view('dashboard', compact('stats'));
    }
}
