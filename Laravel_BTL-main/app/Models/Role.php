<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Role extends Model
{
    protected $table = 'Roles';
    protected $primaryKey = 'RoleID';
    public $timestamps = false;

    protected $fillable = [
        'RoleName',
        'Description',
    ];

    public function accounts(): HasMany
    {
        return $this->hasMany(User::class, 'RoleID', 'RoleID');
    }
}
