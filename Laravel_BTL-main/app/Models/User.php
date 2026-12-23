<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;

/**
 * Ánh xạ tới bảng dbo.Accounts trong PharmacyManagementDB (SQL Server)
 */
class User extends Authenticatable
{
    use HasFactory, Notifiable;

    protected $table = 'Accounts';
    protected $primaryKey = 'AccountID';
    public $timestamps = false;

    protected $fillable = [
        'Username',
        'PasswordHash',
        'EmployeeID',
        'RoleID',
        'IsActive',
        'LastLoginAt',
        'CreatedAt',
    ];

    protected $hidden = [
        'PasswordHash',
    ];

    protected function casts(): array
    {
        return [
            'IsActive' => 'boolean',
            'LastLoginAt' => 'datetime',
            'CreatedAt' => 'datetime',
        ];
    }

    /**
     * Cột mật khẩu tùy chỉnh cho Laravel Auth
     */
    public function getAuthPassword(): string
    {
        return (string) $this->PasswordHash;
    }

    /**
     * Bảng Accounts không có cột remember_token
     */
    public function getRememberTokenName(): string
    {
        return '';
    }

    public function employee(): BelongsTo
    {
        return $this->belongsTo(Employee::class, 'EmployeeID', 'EmployeeID');
    }

    public function roleRecord(): BelongsTo
    {
        return $this->belongsTo(Role::class, 'RoleID', 'RoleID');
    }

    public function invoices(): HasMany
    {
        return $this->hasMany(Invoice::class, 'EmployeeID', 'EmployeeID');
    }

    public function isAdmin(): bool
    {
        $roleName = mb_strtolower((string) ($this->roleRecord?->RoleName ?? ''));
        return str_contains($roleName, 'quản lý') || str_contains($roleName, 'admin');
    }

    // Accessors tương thích với giao diện Blade cũ
    public function getIdAttribute(): int
    {
        return (int) $this->attributes['AccountID'];
    }

    public function getNameAttribute(): string
    {
        return (string) ($this->employee?->FullName ?? $this->Username);
    }

    public function getEmailAttribute(): string
    {
        return (string) ($this->employee?->Email ?? $this->Username);
    }

    public function getPhoneAttribute(): ?string
    {
        return $this->employee?->Phone;
    }

    public function getRoleAttribute(): string
    {
        return $this->isAdmin() ? 'admin' : 'pharmacist';
    }

    public function getStatusAttribute(): string
    {
        return $this->IsActive ? 'active' : 'inactive';
    }

    public function getSalaryAttribute(): float
    {
        return 0.0;
    }

    public function getRoleNameAttribute(): string
    {
        return (string) ($this->roleRecord?->RoleName ?? 'Nhân viên');
    }

    public function getFormattedSalaryAttribute(): string
    {
        return $this->employee?->Position ?? '—';
    }
}
