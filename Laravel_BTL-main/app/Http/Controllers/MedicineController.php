<?php

namespace App\Http\Controllers;

use App\Models\Category;
use App\Models\DrugBatch;
use App\Models\DrugUnit;
use App\Models\Manufacturer;
use App\Models\Medicine;
use App\Models\Supplier;
use App\Models\Unit;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class MedicineController extends Controller
{
    public function index(Request $request)
    {
        $query = Medicine::with(['category', 'manufacturer', 'baseUnit', 'drugUnits.unit', 'batches'])
            ->where('IsActive', 1);

        if ($request->filled('search')) {
            $search = trim($request->search);
            $query->where(function ($q) use ($search) {
                $q->where('DrugName', 'like', "%{$search}%")
                  ->orWhere('DrugCode', 'like', "%{$search}%")
                  ->orWhere('ActiveIngredient', 'like', "%{$search}%");
            });
        }

        if ($request->filled('category_id')) {
            $query->where('CategoryID', $request->category_id);
        }

        if ($request->filled('expiry_status')) {
            $today = Carbon::today()->toDateString();
            $plus30 = Carbon::today()->addDays(30)->toDateString();
            if ($request->expiry_status === 'expired') {
                $query->whereHas('batches', fn ($q) => $q->where('QuantityOnHand', '>', 0)->where('ExpiryDate', '<=', $today));
            } elseif ($request->expiry_status === 'expiring') {
                $query->whereHas('batches', fn ($q) => $q->where('QuantityOnHand', '>', 0)->whereBetween('ExpiryDate', [$today, $plus30]));
            }
        }

        $medicines = $query->orderBy('DrugID', 'desc')->paginate(10)->withQueryString();
        $categories = Category::orderBy('CategoryName')->get();

        return view('medicines.index', compact('medicines', 'categories'));
    }

    public function create()
    {
        $categories = Category::orderBy('CategoryName')->get();
        $suppliers = Supplier::where('IsActive', 1)->orderBy('SupplierName')->get();
        $defaultUnits = Unit::orderBy('UnitName')->pluck('UnitName')->toArray();

        return view('medicines.create', compact('categories', 'suppliers', 'defaultUnits'));
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:150'],
            'code' => ['required', 'string', 'max:20', 'unique:Drugs,DrugCode'],
            'category_id' => ['required', 'exists:DrugCategories,CategoryID'],
            'unit' => ['required', 'string', 'max:50'],
            'price' => ['required', 'numeric', 'min:1'],
            'stock' => ['required', 'integer', 'min:0'],
            'expiry_date' => ['required', 'date'],
            'description' => ['nullable', 'string', 'max:150'],
        ], [
            'name.required' => 'Vui lòng nhập tên thuốc.',
            'code.required' => 'Vui lòng nhập mã thuốc.',
            'code.unique' => 'Mã thuốc này đã tồn tại trong hệ thống.',
            'category_id.required' => 'Vui lòng chọn danh mục thuốc.',
            'price.min' => 'Giá bán phải lớn hơn 0.',
            'stock.min' => 'Số lượng tồn kho không được âm.',
        ]);

        DB::transaction(function () use ($validated) {
            $unit = Unit::firstOrCreate(['UnitName' => trim($validated['unit'])]);
            $manufacturer = Manufacturer::first() ?? Manufacturer::create([
                'ManufacturerName' => 'Nội địa',
                'Country' => 'Việt Nam',
            ]);

            $drug = Medicine::create([
                'DrugCode' => $validated['code'],
                'DrugName' => $validated['name'],
                'ActiveIngredient' => $validated['description'] ?: $validated['name'],
                'CategoryID' => $validated['category_id'],
                'ManufacturerID' => $manufacturer->ManufacturerID,
                'BaseUnitID' => $unit->UnitID,
                'IsPrescription' => 0,
                'MinStockQty' => 10,
                'IsActive' => 1,
            ]);

            DrugUnit::create([
                'DrugID' => $drug->DrugID,
                'UnitID' => $unit->UnitID,
                'ConversionRate' => 1,
                'SellingPrice' => $validated['price'],
                'IsDefaultSale' => 1,
            ]);

            if ((int) $validated['stock'] > 0) {
                $exp = Carbon::parse($validated['expiry_date']);
                $mfg = $exp->copy()->subYear();
                if ($mfg->gte($exp)) {
                    $mfg = $exp->copy()->subDay();
                }

                DrugBatch::create([
                    'DrugID' => $drug->DrugID,
                    'BatchNumber' => 'LOT-' . strtoupper($validated['code']) . '-' . date('ym'),
                    'ManufactureDate' => $mfg->toDateString(),
                    'ExpiryDate' => $exp->toDateString(),
                    'ImportUnitCost' => max(1, round((float) $validated['price'] * 0.7, 2)),
                    'QuantityOnHand' => (int) $validated['stock'],
                    'Status' => $exp->isPast() ? 'EXPIRED' : 'ACTIVE',
                ]);
            }
        });

        return redirect()->route('medicines.index')
            ->with('success', 'Thêm thuốc "' . $validated['name'] . '" vào kho thành công!');
    }

    public function show(Medicine $medicine)
    {
        $medicine->load(['category', 'manufacturer', 'baseUnit', 'drugUnits.unit', 'batches']);
        return view('medicines.show', compact('medicine'));
    }

    public function edit(Medicine $medicine)
    {
        $medicine->load(['category', 'manufacturer', 'baseUnit', 'drugUnits.unit', 'batches']);
        $categories = Category::orderBy('CategoryName')->get();
        $suppliers = Supplier::where('IsActive', 1)->orderBy('SupplierName')->get();
        $defaultUnits = Unit::orderBy('UnitName')->pluck('UnitName')->toArray();

        return view('medicines.edit', compact('medicine', 'categories', 'suppliers', 'defaultUnits'));
    }

    public function update(Request $request, Medicine $medicine)
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:150'],
            'code' => ['required', 'string', 'max:20', 'unique:Drugs,DrugCode,' . $medicine->DrugID . ',DrugID'],
            'category_id' => ['required', 'exists:DrugCategories,CategoryID'],
            'unit' => ['required', 'string', 'max:50'],
            'price' => ['required', 'numeric', 'min:1'],
            'description' => ['nullable', 'string', 'max:150'],
        ]);

        DB::transaction(function () use ($medicine, $validated) {
            $unit = Unit::firstOrCreate(['UnitName' => trim($validated['unit'])]);

            $medicine->update([
                'DrugCode' => $validated['code'],
                'DrugName' => $validated['name'],
                'CategoryID' => $validated['category_id'],
                'ActiveIngredient' => $validated['description'] ?: $medicine->ActiveIngredient,
            ]);

            $defaultDrugUnit = $medicine->getDefaultDrugUnit();
            if ($defaultDrugUnit) {
                $defaultDrugUnit->update([
                    'UnitID' => $unit->UnitID,
                    'SellingPrice' => $validated['price'],
                ]);
            } else {
                DrugUnit::create([
                    'DrugID' => $medicine->DrugID,
                    'UnitID' => $unit->UnitID,
                    'ConversionRate' => 1,
                    'SellingPrice' => $validated['price'],
                    'IsDefaultSale' => 1,
                ]);
            }
        });

        return redirect()->route('medicines.index')
            ->with('success', 'Cập nhật thông tin thuốc "' . $validated['name'] . '" thành công!');
    }

    public function destroy(Medicine $medicine)
    {
        $name = $medicine->name;
        // Tuân thủ BR03: xóa mềm (IsActive = 0) để giữ toàn vẹn lịch sử lô/hóa đơn
        $medicine->update(['IsActive' => 0]);

        return redirect()->route('medicines.index')
            ->with('success', 'Đã ngừng kinh doanh thuốc "' . $name . '" thành công!');
    }
}
