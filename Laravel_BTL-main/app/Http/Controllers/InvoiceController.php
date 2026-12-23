<?php

namespace App\Http\Controllers;

use App\Models\Customer;
use App\Models\DrugBatch;
use App\Models\Invoice;
use App\Models\Medicine;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;

class InvoiceController extends Controller
{
    public function index(Request $request)
    {
        $query = Invoice::with(['customer', 'employee', 'details']);

        if ($request->filled('search')) {
            $search = trim($request->search);
            $query->where(function ($q) use ($search) {
                $q->where('InvoiceCode', 'like', "%{$search}%")
                  ->orWhereHas('customer', function ($cq) use ($search) {
                      $cq->where('FullName', 'like', "%{$search}%")
                         ->orWhere('Phone', 'like', "%{$search}%");
                  });
            });
        }

        if ($request->filled('payment_method')) {
            $map = ['cash' => 'CASH', 'transfer' => 'BANK_TRANSFER', 'card' => 'CARD'];
            if (isset($map[$request->payment_method])) {
                $query->where('PaymentMethod', $map[$request->payment_method]);
            }
        }

        if ($request->filled('status')) {
            $map = ['paid' => 'COMPLETED', 'cancelled' => 'CANCELLED'];
            if (isset($map[$request->status])) {
                $query->where('Status', $map[$request->status]);
            }
        }

        $invoices = $query->orderBy('InvoiceDate', 'desc')->paginate(10)->withQueryString();

        return view('invoices.index', compact('invoices'));
    }

    public function create(Request $request)
    {
        $medicines = Medicine::with(['category', 'baseUnit', 'drugUnits.unit', 'batches'])
            ->where('IsActive', 1)
            ->orderBy('DrugName')
            ->get()
            ->filter(fn (Medicine $m) => $m->stock > 0)
            ->values();

        $rowCount = max(1, min(15, (int) $request->query('rows', 1)));

        return view('invoices.create', compact('medicines', 'rowCount'));
    }

    /**
     * Lưu hóa đơn và gọi trực tiếp Stored Procedure dbo.sp_SellDrug_FEFO trên SQL Server
     * để tự động tách lô FEFO, lưu UnitCostSnapshot, trừ tồn kho & tính SubTotal.
     */
    public function store(Request $request)
    {
        $validated = $request->validate([
            'customer_name' => ['required', 'string', 'max:100'],
            'customer_phone' => ['nullable', 'string', 'max:15'],
            'payment_method' => ['required', 'in:cash,transfer,card'],
            'note' => ['nullable', 'string', 'max:150'],
            'items' => ['required', 'array', 'min:1'],
            'items.*.medicine_id' => ['nullable', 'exists:Drugs,DrugID'],
            'items.*.quantity' => ['nullable', 'integer', 'min:1'],
        ], [
            'customer_name.required' => 'Vui lòng nhập tên khách hàng.',
            'items.required' => 'Vui lòng chọn ít nhất một loại thuốc để bán.',
        ]);

        // Loại bỏ các dòng trống người dùng không chọn thuốc
        $items = array_values(array_filter($validated['items'], fn ($item) => !empty($item['medicine_id']) && !empty($item['quantity'])));
        if (empty($items)) {
            return back()->withInput()->with('error', 'Vui lòng chọn ít nhất một loại thuốc và nhập số lượng bán.');
        }

        $paymentMap = [
            'cash' => 'CASH',
            'transfer' => 'BANK_TRANSFER',
            'card' => 'CARD',
        ];

        try {
            $invoice = DB::transaction(function () use ($validated, $items, $paymentMap) {
                $customerId = null;
                if (!empty($validated['customer_phone'])) {
                    $customer = Customer::firstOrCreate(
                        ['Phone' => trim($validated['customer_phone'])],
                        [
                            'CustomerCode' => 'KH' . substr(uniqid(), -6),
                            'FullName' => trim($validated['customer_name']),
                            'LoyaltyPoints' => 0,
                            'IsActive' => 1,
                        ]
                    );
                    $customerId = $customer->CustomerID;
                }

                $code = 'HD' . date('Ymd') . strtoupper(substr(uniqid(), -4));

                $invoice = Invoice::create([
                    'InvoiceCode' => $code,
                    'InvoiceDate' => now(),
                    'CustomerID' => $customerId,
                    'EmployeeID' => Auth::user()->EmployeeID,
                    'DoctorName' => $validated['note'] ?? null,
                    'SubTotal' => 0,
                    'DiscountAmount' => 0,
                    'PaymentMethod' => $paymentMap[$validated['payment_method']],
                    'Status' => 'COMPLETED',
                ]);

                foreach ($items as $item) {
                    $drug = Medicine::with('drugUnits')->findOrFail((int) $item['medicine_id']);
                    $defaultUnit = $drug->getDefaultDrugUnit();
                    $unitId = $defaultUnit ? $defaultUnit->UnitID : $drug->BaseUnitID;

                    // Gọi Stored Procedure bán hàng tự động tách lô FEFO (SQL Server)
                    DB::statement('EXEC dbo.sp_SellDrug_FEFO ?, ?, ?, ?', [
                        $invoice->InvoiceID,
                        $drug->DrugID,
                        $unitId,
                        (int) $item['quantity'],
                    ]);
                }

                return $invoice->fresh();
            });

            return redirect()->route('invoices.show', $invoice)
                ->with('success', 'Tạo hóa đơn bán thuốc ' . $invoice->code . ' thành công (xuất kho tự động theo FEFO)!');
        } catch (\Throwable $e) {
            return back()->withInput()->with('error', 'Lỗi khi tạo hóa đơn: ' . $e->getMessage());
        }
    }

    public function show(Invoice $invoice)
    {
        $invoice->load(['customer', 'employee', 'details.batch.drug.category', 'details.batch.drug.baseUnit', 'details.unit']);

        return view('invoices.show', compact('invoice'));
    }

    /**
     * Hủy hóa đơn và hoàn trả đúng số lượng về từng lô đã xuất trong TRANSACTION
     */
    public function update(Request $request, Invoice $invoice)
    {
        try {
            DB::transaction(function () use ($invoice) {
                $lockedInvoice = Invoice::with('details')
                    ->where('InvoiceID', $invoice->InvoiceID)
                    ->lockForUpdate()
                    ->firstOrFail();

                if ($lockedInvoice->Status !== 'COMPLETED') {
                    throw new \Exception('Hóa đơn đã bị hủy trước đó.');
                }

                $lockedInvoice->update(['Status' => 'CANCELLED']);

                foreach ($lockedInvoice->details as $detail) {
                    $restoreQty = (int) $detail->Quantity * (int) $detail->ConversionRate;
                    DrugBatch::where('BatchID', $detail->BatchID)
                        ->increment('QuantityOnHand', $restoreQty);
                }
            });

            return back()->with('success', 'Hủy hóa đơn và hoàn trả tồn kho theo đúng lô thành công!');
        } catch (\Throwable $e) {
            return back()->with('error', 'Lỗi: ' . $e->getMessage());
        }
    }
}
