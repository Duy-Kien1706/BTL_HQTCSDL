<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Category extends Model
{
    use HasFactory;

    protected $table = 'DrugCategories';
    protected $primaryKey = 'CategoryID';
    public $timestamps = false;

    protected $fillable = [
        'CategoryName',
        'Description',
    ];

    /**
     * Danh sách thuốc thuộc nhóm này
     */
    public function medicines(): HasMany
    {
        return $this->hasMany(Medicine::class, 'CategoryID', 'CategoryID');
    }

    // Accessors tương thích với giao diện Blade cũ
    public function getIdAttribute(): int
    {
        return (int) $this->attributes['CategoryID'];
    }

    public function getNameAttribute(): string
    {
        return (string) ($this->attributes['CategoryName'] ?? '');
    }

    public function getDescriptionAttribute(): ?string
    {
        return $this->attributes['Description'] ?? null;
    }

    public function getCreatedAtAttribute(): null
    {
        return null;
    }
}
