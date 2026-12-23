<?php

namespace App\Models;

use Carbon\Carbon;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Invoice extends Model
{
    use HasFactory;

    protected $table = 'SalesInvoices';
    protected $primaryKey = 'InvoiceID';
    public $timestamps = false;

    // Không ghi vào cột FinalAmount vì đây là computed column PERSISTED
    protected $fillable = [
        'InvoiceCode',
        'InvoiceDate',
        'CustomerID',
        'EmployeeID',
        'DoctorName',
        'HospitalName',
        'PrescriptionRef',
        'SubTotal',
        'DiscountAmount',
        'PaymentMethod',
        'Status',
    ];

    protected function casts(): array
    {
        return [
            'InvoiceDate' => 'datetime',
            'SubTotal' => 'decimal:2',
            'DiscountAmount' => 'decimal:2',
            'FinalAmount' => 'decimal:2',
        ];
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(Customer::class, 'CustomerID', 'CustomerID');
    }

    public function employee(): BelongsTo
    {
        return $this->belongsTo(Employee::class, 'EmployeeID', 'EmployeeID');
    }

    public function details(): HasMany
    {
        return $this->hasMany(InvoiceDetail::class, 'InvoiceID', 'InvoiceID');
    }

    // Accessors tương thích với giao diện Blade cũ
    public function getIdAttribute(): int
    {
        return (int) $this->attributes['InvoiceID'];
    }

    public function getCodeAttribute(): string
    {
        return (string) ($this->attributes['InvoiceCode'] ?? '');
    }

    public function getCustomerNameAttribute(): string
    {
        return $this->customer?->FullName ?? 'Khách mua lẻ';
    }

    public function getCustomerPhoneAttribute(): ?string
    {
        return $this->customer?->Phone;
    }

    public function getUserAttribute(): ?object
    {
        if ($this->employee) {
            return (object) [
                'id' => $this->employee->EmployeeID,
                'name' => $this->employee->FullName,
            ];
        }
        return null;
    }

    public function getTotalAmountAttribute(): float
    {
        return (float) ($this->attributes['FinalAmount'] ?? ($this->SubTotal - $this->DiscountAmount));
    }

    public function getPaymentMethodAttribute(): string
    {
        return match ($this->attributes['PaymentMethod'] ?? 'CASH') {
            'BANK_TRANSFER' => 'transfer',
            'CARD' => 'card',
            default => 'cash',
        };
    }

    public function getStatusAttribute(): string
    {
        return match ($this->attributes['Status'] ?? 'COMPLETED') {
            'CANCELLED' => 'cancelled',
            default => 'paid',
        };
    }

    public function getCreatedAtAttribute(): ?Carbon
    {
        return $this->InvoiceDate ? Carbon::parse($this->InvoiceDate) : null;
    }

    public function getNoteAttribute(): ?string
    {
        $parts = array_filter([
            $this->DoctorName ? 'Bác sĩ: ' . $this->DoctorName : null,
            $this->HospitalName ? 'Bệnh viện: ' . $this->HospitalName : null,
            $this->PrescriptionRef ? 'Mã đơn: ' . $this->PrescriptionRef : null,
        ]);
        return !empty($parts) ? implode(' | ', $parts) : null;
    }

    public function getFormattedTotalAmountAttribute(): string
    {
        return number_format($this->total_amount, 0, ',', '.') . ' VNĐ';
    }
}
