<?php

namespace App\Http\Controllers;

use App\Models\Employee;
use App\Models\Role;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class StaffController extends Controller
{
    public function index(Request $request)
    {
        $query = User::with(['employee', 'roleRecord']);

        if ($request->filled('search')) {
            $search = trim($request->search);
            $query->where(function ($q) use ($search) {
                $q->where('Username', 'like', "%{$search}%")
                  ->orWhereHas('employee', function ($eq) use ($search) {
                      $eq->where('FullName', 'like', "%{$search}%")
                         ->orWhere('Email', 'like', "%{$search}%")
                         ->orWhere('Phone', 'like', "%{$search}%");
                  });
            });
        }

        if ($request->filled('role')) {
            $roleName = $request->role === 'admin' ? 'Quản lý' : 'Dược sĩ';
            $query->whereHas('roleRecord', fn ($rq) => $rq->where('RoleName', 'like', "%{$roleName}%"));
        }

        if ($request->filled('status')) {
            $query->where('IsActive', $request->status === 'active' ? 1 : 0);
        }

        $staffs = $query->orderBy('AccountID', 'desc')->paginate(10)->withQueryString();

        return view('staff.index', compact('staffs'));
    }

    public function create()
    {
        return view('staff.create');
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:100'],
            'email' => ['required', 'string', 'email', 'max:100', 'unique:Employees,Email'],
            'phone' => ['required', 'string', 'max:15', 'unique:Employees,Phone'],
            'role' => ['required', 'in:admin,pharmacist'],
            'status' => ['required', 'in:active,inactive'],
            'password' => ['required', 'string', 'min:6'],
        ]);

        DB::transaction(function () use ($validated) {
            $roleName = $validated['role'] === 'admin' ? 'Quản lý' : 'Dược sĩ';
            $role = Role::where('RoleName', $roleName)->firstOrFail();

            $emp = Employee::create([
                'EmployeeCode' => 'NV' . substr(uniqid(), -5),
                'FullName' => $validated['name'],
                'Phone' => $validated['phone'],
                'Email' => $validated['email'],
                'Position' => $roleName,
                'HireDate' => now()->toDateString(),
                'IsActive' => $validated['status'] === 'active' ? 1 : 0,
            ]);

            $username = explode('@', $validated['email'])[0];
            if (User::where('Username', $username)->exists()) {
                $username .= substr(uniqid(), -3);
            }

            User::create([
                'Username' => $username,
                'PasswordHash' => Hash::make($validated['password']),
                'EmployeeID' => $emp->EmployeeID,
                'RoleID' => $role->RoleID,
                'IsActive' => $validated['status'] === 'active' ? 1 : 0,
                'CreatedAt' => now(),
            ]);
        });

        return redirect()->route('staff.index')
            ->with('success', 'Thêm nhân viên "' . $validated['name'] . '" thành công!');
    }

    public function edit(User $staff)
    {
        $staff->load(['employee', 'roleRecord']);
        return view('staff.edit', compact('staff'));
    }

    public function update(Request $request, User $staff)
    {
        $empId = $staff->EmployeeID;
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:100'],
            'email' => ['required', 'string', 'email', 'max:100', 'unique:Employees,Email,' . $empId . ',EmployeeID'],
            'phone' => ['required', 'string', 'max:15', 'unique:Employees,Phone,' . $empId . ',EmployeeID'],
            'role' => ['required', 'in:admin,pharmacist'],
            'status' => ['required', 'in:active,inactive'],
            'password' => ['nullable', 'string', 'min:6'],
        ]);

        DB::transaction(function () use ($staff, $validated) {
            $roleName = $validated['role'] === 'admin' ? 'Quản lý' : 'Dược sĩ';
            $role = Role::where('RoleName', $roleName)->firstOrFail();
            $isActive = $validated['status'] === 'active' ? 1 : 0;

            $staff->employee?->update([
                'FullName' => $validated['name'],
                'Email' => $validated['email'],
                'Phone' => $validated['phone'],
                'Position' => $roleName,
                'IsActive' => $isActive,
            ]);

            $accountData = [
                'RoleID' => $role->RoleID,
                'IsActive' => $isActive,
            ];
            if (!empty($validated['password'])) {
                $accountData['PasswordHash'] = Hash::make($validated['password']);
            }
            $staff->update($accountData);
        });

        return redirect()->route('staff.index')
            ->with('success', 'Cập nhật thông tin nhân viên "' . $validated['name'] . '" thành công!');
    }

    public function destroy(User $staff)
    {
        if ($staff->AccountID === Auth::id()) {
            return redirect()->route('staff.index')
                ->with('error', 'Bạn không thể tự khóa tài khoản đang đăng nhập!');
        }

        $name = $staff->name;
        // Tuân thủ BR03: vô hiệu hóa thay vì xóa cứng tài khoản đã phát sinh giao dịch
        $staff->update(['IsActive' => 0]);
        $staff->employee?->update(['IsActive' => 0]);

        return redirect()->route('staff.index')
            ->with('success', 'Đã vô hiệu hóa tài khoản "' . $name . '" thành công!');
    }
}
