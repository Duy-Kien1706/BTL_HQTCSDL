<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Facades\DB;

class Supplier extends Model
{
    use HasFactory;

    protected $table = 'Suppliers';
    protected $primaryKey = 'SupplierID';
    public $timestamps = false;

    protected $fillable = [
        'SupplierCode',
        'SupplierName',
        'TaxCode',
        'Phone',
        'Email',
        'Address',
        'ContactPerson',
        'IsActive',
    ];

    protected function casts(): array
    {
        return [
            'IsActive' => 'boolean',
        ];
    }

    /**
     * Số phiếu nhập của nhà cung cấp này
     */
    public function importReceiptsCount(): int
    {
        return DB::table('ImportReceipts')
            ->where('SupplierID', $this->SupplierID)
            ->count();
    }

    /**
     * Tương thích withCount('medicines') trong Blade: đếm số mặt hàng thuốc khác nhau đã nhập từ NCC
     */
    public function getMedicinesCountAttribute(): int
    {
        if (array_key_exists('medicines_count', $this->attributes)) {
            return (int) $this->attributes['medicines_count'];
        }

        return (int) DB::table('ImportReceiptDetails as ird')
            ->join('ImportReceipts as ir', 'ir.ImportReceiptID', '=', 'ird.ImportReceiptID')
            ->where('ir.SupplierID', $this->SupplierID)
            ->distinct('ird.DrugID')
            ->count('ird.DrugID');
    }

    // Accessors tương thích với giao diện Blade cũ
    public function getIdAttribute(): int
    {
        return (int) $this->attributes['SupplierID'];
    }

    public function getCodeAttribute(): string
    {
        return (string) ($this->attributes['SupplierCode'] ?? '');
    }

    public function getNameAttribute(): string
    {
        return (string) ($this->attributes['SupplierName'] ?? '');
    }

    public function getPhoneAttribute(): ?string
    {
        return $this->attributes['Phone'] ?? null;
    }

    public function getEmailAttribute(): ?string
    {
        return $this->attributes['Email'] ?? null;
    }

    public function getAddressAttribute(): ?string
    {
        return $this->attributes['Address'] ?? null;
    }

    public function getDescriptionAttribute(): ?string
    {
        return $this->attributes['ContactPerson'] ?? null;
    }
}
