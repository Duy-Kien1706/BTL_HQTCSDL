<?php

namespace App\Http\Controllers;

use App\Models\Category;
use Illuminate\Http\Request;

class CategoryController extends Controller
{
    public function index(Request $request)
    {
        $query = Category::withCount('medicines');

        if ($request->filled('search')) {
            $search = trim($request->search);
            $query->where(function ($q) use ($search) {
                $q->where('CategoryName', 'like', "%{$search}%")
                  ->orWhere('Description', 'like', "%{$search}%");
            });
        }

        $categories = $query->orderBy('CategoryName', 'asc')->paginate(10)->withQueryString();

        return view('categories.index', compact('categories'));
    }

    public function create()
    {
        return view('categories.create');
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:100', 'unique:DrugCategories,CategoryName'],
            'description' => ['nullable', 'string', 'max:255'],
        ], [
            'name.required' => 'Vui lòng nhập tên danh mục.',
            'name.unique' => 'Tên danh mục này đã tồn tại.',
            'name.max' => 'Tên danh mục không được vượt quá 100 ký tự.',
        ]);

        Category::create([
            'CategoryName' => $validated['name'],
            'Description' => $validated['description'] ?? null,
        ]);

        return redirect()->route('categories.index')
            ->with('success', 'Thêm danh mục "' . $validated['name'] . '" thành công!');
    }

    public function edit(Category $category)
    {
        return view('categories.edit', compact('category'));
    }

    public function update(Request $request, Category $category)
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:100', 'unique:DrugCategories,CategoryName,' . $category->CategoryID . ',CategoryID'],
            'description' => ['nullable', 'string', 'max:255'],
        ], [
            'name.required' => 'Vui lòng nhập tên danh mục.',
            'name.unique' => 'Tên danh mục này đã tồn tại.',
            'name.max' => 'Tên danh mục không được vượt quá 100 ký tự.',
        ]);

        $category->update([
            'CategoryName' => $validated['name'],
            'Description' => $validated['description'] ?? null,
        ]);

        return redirect()->route('categories.index')
            ->with('success', 'Cập nhật danh mục "' . $validated['name'] . '" thành công!');
    }

    public function destroy(Category $category)
    {
        $medicineCount = $category->medicines()->count();

        if ($medicineCount > 0) {
            return redirect()->route('categories.index')
                ->with('error', 'Không thể xóa danh mục "' . $category->name . '" vì đang có ' . $medicineCount . ' loại thuốc thuộc danh mục này!');
        }

        $name = $category->name;
        $category->delete();

        return redirect()->route('categories.index')
            ->with('success', 'Đã xóa danh mục "' . $name . '" thành công!');
    }
}
