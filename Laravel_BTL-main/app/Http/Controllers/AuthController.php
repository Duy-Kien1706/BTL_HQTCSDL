<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Hash;

class AuthController extends Controller
{
    public function showLoginForm()
    {
        if (Auth::check()) {
            return redirect()->route('dashboard');
        }

        return view('auth.login');
    }

    /**
     * Đăng nhập bằng Username (admin_quan, ds_thuha, tk_hoangphuc...) hoặc Email nhân viên.
     * Hỗ trợ cả SHA-256 (dữ liệu mẫu SQL Server N'...') lẫn bcrypt (tài khoản tạo mới từ Laravel).
     */
    public function login(Request $request)
    {
        $credentials = $request->validate([
            'email' => ['required', 'string'],
            'password' => ['required', 'string'],
        ], [
            'email.required' => 'Vui lòng nhập tên đăng nhập hoặc email.',
            'password.required' => 'Vui lòng nhập mật khẩu.',
        ]);

        $loginInput = trim($credentials['email']);
        $plainPassword = $credentials['password'];

        $account = User::with(['employee', 'roleRecord'])
            ->where('Username', $loginInput)
            ->orWhereHas('employee', fn ($q) => $q->where('Email', $loginInput))
            ->first();

        if (!$account) {
            return back()->withErrors([
                'email' => 'Tài khoản hoặc mật khẩu không chính xác.',
            ])->onlyInput('email');
        }

        $storedHash = (string) $account->PasswordHash;

        // Khớp HASHBYTES('SHA2_256', N'...') của SQL Server (UTF-16LE hex uppercase)
        $sha256Utf16 = strtoupper(hash('sha256', mb_convert_encoding($plainPassword, 'UTF-16LE', 'UTF-8')));
        // Phòng trường hợp lưu SHA-256 UTF-8 thường hoặc bcrypt từ Laravel
        $sha256Utf8 = strtoupper(hash('sha256', $plainPassword));
        $passwordValid = strtoupper($storedHash) === $sha256Utf16
            || strtoupper($storedHash) === $sha256Utf8
            || (str_starts_with($storedHash, '$2') && Hash::check($plainPassword, $storedHash));

        if (!$passwordValid) {
            return back()->withErrors([
                'email' => 'Tài khoản hoặc mật khẩu không chính xác.',
            ])->onlyInput('email');
        }

        if (!$account->IsActive || ($account->employee && !$account->employee->IsActive)) {
            return back()->withErrors([
                'email' => 'Tài khoản này đã ngừng hoạt động. Vui lòng liên hệ Quản trị viên.',
            ])->onlyInput('email');
        }

        Auth::login($account);
        $account->update(['LastLoginAt' => now()]);
        $request->session()->regenerate();

        return redirect()->intended(route('dashboard'))
            ->with('success', 'Đăng nhập thành công! Chào mừng ' . $account->name . '.');
    }

    public function logout(Request $request)
    {
        Auth::logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('login')
            ->with('success', 'Đã đăng xuất tài khoản thành công.');
    }
}
