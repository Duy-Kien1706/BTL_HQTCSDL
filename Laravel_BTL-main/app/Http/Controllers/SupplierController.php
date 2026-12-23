<?php

namespace App\Http\Controllers;

use App\Models\Supplier;
use Illuminate\Http\Request;

class SupplierController extends Controller
{
    public function index(Request $request)
    {
        $query = Supplier::where('IsActive', 1);

        if ($request->filled('search')) {
            $search = trim($request->search);
            $query->where(function ($q) use ($search) {
                $q->where('SupplierName', 'like', "%{$search}%")
                  ->orWhere('SupplierCode', 'like', "%{$search}%")
                  ->orWhere('Phone', 'like', "%{$search}%")
                  ->orWhere('Email', 'like', "%{$search}%")
                  ->orWhere('Address', 'like', "%{$search}%");
            });
        }

        $suppliers = $query->orderBy('SupplierID', 'desc')->paginate(10)->withQueryString();

        return view('suppliers.index', compact('suppliers'));
    }

    public function create()
    {
        return view('suppliers.create');
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
            'code' => ['required', 'string', 'max:20', 'unique:Suppliers,SupplierCode'],
            'name' => ['required', 'string', 'max:150'],
            'phone' => ['required', 'string', 'max:15'],
            'email' => ['nullable', 'email', 'max:100'],
            'address' => ['nullable', 'string', 'max:255'],
            'description' => ['nullable', 'string', 'max:100'],
        ], [
            'code.required' => 'Vui lòng nhập mã nhà cung cấp.',
            'code.unique' => 'Mã nhà cung cấp này đã tồn tại trong hệ thống.',
            'name.required' => 'Vui lòng nhập tên nhà cung cấp.',
            'phone.required' => 'Vui lòng nhập số điện thoại nhà cung cấp.',
            'email.email' => 'Địa chỉ email không đúng định dạng.',
        ]);

        Supplier::create([
            'SupplierCode' => $validated['code'],
            'SupplierName' => $validated['name'],
            'Phone' => $validated['phone'],
            'Email' => $validated['email'] ?? null,
            'Address' => $validated['address'] ?? null,
            'ContactPerson' => $validated['description'] ?? null,
            'IsActive' => 1,
        ]);

        return redirect()->route('suppliers.index')
            ->with('success', 'Thêm nhà cung cấp "' . $validated['name'] . '" thành công!');
    }

    public function edit(Supplier $supplier)
    {
        return view('suppliers.edit', compact('supplier'));
    }

    public function update(Request $request, Supplier $supplier)
    {
        $validated = $request->validate([
            'code' => ['required', 'string', 'max:20', 'unique:Suppliers,SupplierCode,' . $supplier->SupplierID . ',SupplierID'],
            'name' => ['required', 'string', 'max:150'],
            'phone' => ['required', 'string', 'max:15'],
            'email' => ['nullable', 'email', 'max:100'],
            'address' => ['nullable', 'string', 'max:255'],
            'description' => ['nullable', 'string', 'max:100'],
        ], [
            'code.required' => 'Vui lòng nhập mã nhà cung cấp.',
            'code.unique' => 'Mã nhà cung cấp này đã thuộc về đơn vị khác.',
            'name.required' => 'Vui lòng nhập tên nhà cung cấp.',
            'phone.required' => 'Vui lòng nhập số điện thoại nhà cung cấp.',
            'email.email' => 'Địa chỉ email không đúng định dạng.',
        ]);

        $supplier->update([
            'SupplierCode' => $validated['code'],
            'SupplierName' => $validated['name'],
            'Phone' => $validated['phone'],
            'Email' => $validated['email'] ?? null,
            'Address' => $validated['address'] ?? null,
            'ContactPerson' => $validated['description'] ?? null,
        ]);

        return redirect()->route('suppliers.index')
            ->with('success', 'Cập nhật nhà cung cấp "' . $validated['name'] . '" thành công!');
    }

    public function destroy(Supplier $supplier)
    {
        $name = $supplier->name;

        // Tuân thủ BR03: không xóa cứng nếu đã có phiếu nhập
        if ($supplier->importReceiptsCount() > 0) {
            $supplier->update(['IsActive' => 0]);
            return redirect()->route('suppliers.index')
                ->with('success', 'Nhà cung cấp "' . $name . '" đã phát sinh phiếu nhập nên được chuyển sang ngừng hợp tác (soft delete).');
        }

        $supplier->delete();

        return redirect()->route('suppliers.index')
            ->with('success', 'Đã xóa nhà cung cấp "' . $name . '" thành công!');
    }
}
